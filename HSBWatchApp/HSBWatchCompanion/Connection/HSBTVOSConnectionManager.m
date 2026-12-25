//
//  HSBTVOSConnectionManager.m
//  HSBWatchCompanion
//

#import "HSBTVOSConnectionManager.h"
#import "HSBTVOSKeychainStore.h"
#import "HSBTVOSMessageParser.h"
#import "HSBTVOSInboundDispatcher.h"
#import "HSBTVOSPairingCoordinator.h"
#import "HSBTVOSHeartbeatCoordinator.h"
#import "HSBTVOSTCPConnector.h"
#import <UIKit/UIKit.h>

@interface HSBTVOSConnectionManager () <HSBTVOSPairingCoordinatorDelegate, HSBTVOSHeartbeatCoordinatorDelegate, HSBTVOSTCPConnectorDelegate>

@property (nonatomic, assign) BOOL isConnected;
@property (nonatomic, strong, nullable) nw_connection_t connection;
@property (nonatomic, copy, nullable) NSString *deviceName;
@property (nonatomic, copy, nullable) NSString *connectedTVID;
@property (nonatomic, copy, nullable) NSString *connectedPlatform;
@property (nonatomic, strong, nullable) nw_endpoint_t currentEndpoint;
@property (nonatomic, strong) dispatch_queue_t queue;
@property (nonatomic, strong) HSBTVOSPairingCoordinator *pairingCoordinator;
@property (nonatomic, strong) HSBTVOSHeartbeatCoordinator *heartbeatCoordinator;
@property (nonatomic, strong) HSBTVOSTCPConnector *tcpConnector;
@property (nonatomic, assign) NSUInteger connectionGeneration;
@property (nonatomic, assign) BOOL isAppInBackground;
@property (nonatomic, strong, nullable) NSDate *lastReceivedMessageDate;
@property (nonatomic, strong, nullable) NSDate *lastConnectStartedDate;

@end

@implementation HSBTVOSConnectionManager

+ (instancetype)sharedManager {
    static HSBTVOSConnectionManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[HSBTVOSConnectionManager alloc] init];
    });
    return instance;
}

+ (NSArray<NSDictionary<NSString *, NSString *> *> *)pairedTVRecords {
    return [HSBTVOSKeychainStore pairedTVRecords];
}

- (BOOL)isReconnecting {
    return self.heartbeatCoordinator.isReconnecting;
}

- (BOOL)isPairingInProgress {
    return self.pairingCoordinator.isAuthenticating || [self.pairingCoordinator isPairingTokenActive];
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _queue = dispatch_queue_create("com.tanghulu.tvosconnection", DISPATCH_QUEUE_SERIAL);
        _pairingCoordinator = [[HSBTVOSPairingCoordinator alloc] init];
        _pairingCoordinator.delegate = self;
        _heartbeatCoordinator = [[HSBTVOSHeartbeatCoordinator alloc] initWithQueue:_queue];
        _heartbeatCoordinator.delegate = self;
        _tcpConnector = [[HSBTVOSTCPConnector alloc] init];
        _tcpConnector.delegate = self;
        _isConnected = NO;
        _isAppInBackground = NO;
        
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleAppDidEnterBackground) name:UIApplicationDidEnterBackgroundNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleAppWillEnterForeground) name:UIApplicationWillEnterForegroundNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleAppDidBecomeActive) name:UIApplicationDidBecomeActiveNotification object:nil];
    }
    return self;
}

#pragma mark - Lifecycle & Keepalive

- (void)handleAppDidEnterBackground {
    NSLog(@"[BonjourBridge] iPhone app entered background. Suspending active timers.");
    self.isAppInBackground = YES;
    [self.heartbeatCoordinator suspendAll];
}

- (void)handleAppDidBecomeActive {
    if (self.isAppInBackground) {
        [self handleAppWillEnterForeground];
    }
}

- (void)handleAppWillEnterForeground {
    self.isAppInBackground = NO;
    NSLog(@"[BonjourBridge] iPhone app will enter foreground. Checking TV connection state...");
    
    dispatch_async(self.queue, ^{
        if (self.isAppInBackground) {
            return;
        }
        if (self.isConnected && self.connection) {
            NSLog(@"[BonjourBridge] Probing active connection health with ping...");
            [self sendPingProbe];
            [self.heartbeatCoordinator startHeartbeat];
            return;
        }
        
        if (self.connection) {
            NSTimeInterval elapsed = self.lastConnectStartedDate ? [[NSDate date] timeIntervalSinceDate:self.lastConnectStartedDate] : 0;
            if (elapsed > 10.0) {
                NSLog(@"[BonjourBridge] Pending handshake stale (%.1fs); recreating connection.", elapsed);
                [self handleConnectionInterrupted];
                return;
            }
            NSLog(@"[BonjourBridge] Handshake/pairing already in progress; keeping existing connection.");
            return;
        }
        
        NSLog(@"[BonjourBridge] Offline on foreground wake. Triggering immediate reconnect...");
        [self triggerImmediateReconnect];
    });
}

- (void)triggerImmediateReconnect {
    [self.heartbeatCoordinator stopReconnect];
    [self.heartbeatCoordinator resetReconnectAttempts];
    [self performReconnectAttempt];
}

- (void)performReconnectAttempt {
    if (self.isAppInBackground || self.isConnected) {
        return;
    }
    
    NSLog(@"[BonjourBridge] Executing reconnect attempt #%lu...", (unsigned long)self.heartbeatCoordinator.reconnectAttemptCount);
    
    if (self.currentEndpoint && ([self.pairingCoordinator isPairingTokenActive] || self.pairingCoordinator.pairedTVRecord)) {
        NSString *reconnectTVID = self.connectedTVID ?: self.pairingCoordinator.pairedTVRecord[@"tvID"];
        [self connectToEndpoint:self.currentEndpoint deviceName:self.deviceName ?: @"TV" tvID:reconnectTVID];
        return;
    }
    
    BOOL didConnect = [self connectToLastPairedTV];
    if (!didConnect) {
        NSLog(@"[BonjourBridge] Auto-reconnect did not find valid TV record.");
    }
}

- (void)sendPingProbe {
    if (!self.connection || !self.isConnected || self.isAppInBackground) {
        return;
    }
    
    // 心跳静默超时检查：若已超过 25s 未收到任何下行包，立即认定为僵尸连接并重连
    if (self.lastReceivedMessageDate && [[NSDate date] timeIntervalSinceDate:self.lastReceivedMessageDate] > 25.0) {
        NSLog(@"[BonjourBridge] Connection idle >25s without server response. Treating as zombie and reconnecting...");
        [self handleConnectionInterrupted];
        return;
    }
    
    NSDictionary *pingPayload = @{
        HSBRemotePayloadKeyAction: @"ping",
        @"timestamp": @((long long)([[NSDate date] timeIntervalSince1970] * 1000))
    };
    NSData *data = [NSJSONSerialization dataWithJSONObject:pingPayload options:0 error:nil];
    if (!data || data.length == 0) return;
    
    __weak typeof(self) weakSelf = self;
    nw_connection_t curConnection = self.connection;
    NSUInteger curGen = self.connectionGeneration;
    NSDate *probeSentAt = [NSDate date];
    
    nw_connection_send(curConnection, [HSBTVOSKeychainStore createDispatchData:data], NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT, true, ^(nw_error_t sendError) {
        if (sendError) {
            NSLog(@"[BonjourBridge] Ping probe error: %@. Connection interrupted.", sendError);
            if (weakSelf.connection == curConnection && weakSelf.connectionGeneration == curGen) {
                dispatch_async(weakSelf.queue, ^{
                    [weakSelf handleConnectionInterrupted];
                });
            }
        }
    });
    
    // Pong 超时 Watchdog：解决路由器/后台挂起造成的 TCP 半开僵尸连接（send 返回 nil 但收不到 pong）
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), self.queue, ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || strongSelf.isAppInBackground) return;
        if (strongSelf.connection != curConnection || strongSelf.connectionGeneration != curGen || !strongSelf.isConnected) return;
        NSDate *lastRx = strongSelf.lastReceivedMessageDate;
        if (!lastRx || [lastRx compare:probeSentAt] == NSOrderedAscending) {
            NSLog(@"[BonjourBridge] Ping probe timed out (no pong within 3.0s). Reconnecting...");
            [strongSelf handleConnectionInterrupted];
        }
    });
}

- (void)handleConnectionInterrupted {
    self.connectionGeneration++;
    if (self.connection) {
        nw_connection_cancel(self.connection);
        self.connection = nil;
    }
    self.isConnected = NO;
    self.lastReceivedMessageDate = nil;
    self.lastConnectStartedDate = nil;
    self.pairingCoordinator.isAuthenticating = NO;
    [self.heartbeatCoordinator stopHeartbeat];
    
    [[NSNotificationCenter defaultCenter] postNotificationName:HSBTVOSConnectionStateNotification 
                                                        object:self 
                                                      userInfo:@{HSBConnectionStateKeyState: @(nw_connection_state_failed),
                                                                 HSBConnectionStateKeyMessage: @"🔴 Link interrupted. Reconnecting..."}];
    
    if (!self.isAppInBackground) {
        [self.heartbeatCoordinator scheduleReconnectWithDelay:0.5];
    }
}

#pragma mark - HSBTVOSHeartbeatCoordinatorDelegate

- (void)heartbeatCoordinatorDidTriggerPing:(HSBTVOSHeartbeatCoordinator *)coordinator {
    [self sendPingProbe];
}

- (void)heartbeatCoordinatorDidTriggerReconnect:(HSBTVOSHeartbeatCoordinator *)coordinator {
    [self performReconnectAttempt];
}

#pragma mark - TCP Parameters & Connection

- (BOOL)connectToLastPairedTV {
    if (self.isConnected && self.connection) {
        return YES;
    }
    if (([self.pairingCoordinator isPairingTokenActive] && !self.pairingCoordinator.pairedTVRecord) || self.pairingCoordinator.isAuthenticating) {
        NSLog(@"[BonjourBridge] Pairing session in progress; skipping connectToLastPairedTV.");
        if (!self.connection && self.currentEndpoint) {
            [self connectToEndpoint:self.currentEndpoint deviceName:self.deviceName ?: @"糖葫芦TV"];
        }
        return self.currentEndpoint != nil;
    }
    if (self.connection && self.currentEndpoint && self.pairingCoordinator.pairedTVRecord) {
        NSTimeInterval elapsed = self.lastConnectStartedDate ? [[NSDate date] timeIntervalSinceDate:self.lastConnectStartedDate] : 0;
        if (elapsed <= 10.0) {
            NSLog(@"[BonjourBridge] Active reconnect already in progress for %@; skipping connectToLastPairedTV.", self.deviceName ?: @"TV");
            return YES;
        }
        NSLog(@"[BonjourBridge] Active reconnect appears stale (%.1fs); cancelling and retrying for %@.", elapsed, self.deviceName ?: @"TV");
        nw_connection_cancel(self.connection);
        self.connection = nil;
        self.lastConnectStartedDate = nil;
        self.pairingCoordinator.isAuthenticating = NO;
    }
    NSArray *records = [HSBTVOSKeychainStore pairedTVRecords];
    if (records.count == 0) {
        NSLog(@"[BonjourBridge] No paired TV records in Keychain to reconnect.");
        return NO;
    }
    // pairedTVRecords 按时间顺序追加，lastObject 为最近一次成功配对的大屏记录
    NSDictionary *record = records.lastObject;
    [self.pairingCoordinator clearPairingSession];
    self.pairingCoordinator.pairedTVRecord = record;
    NSString *host = record[@"host"];
    NSString *portStr = record[@"port"] ?: @"56789";
    NSString *name = record[@"name"] ?: @"Apple TV";
    if (host.length == 0) return NO;
    NSLog(@"[BonjourBridge] Auto-connecting to last paired TV: %@ (%@:%@)", name, host, portStr);
    nw_endpoint_t endpoint = nw_endpoint_create_host(host.UTF8String, portStr.UTF8String);
    [self connectToEndpoint:endpoint deviceName:name tvID:record[@"tvID"]];
    return YES;
}

- (void)connectToEndpoint:(nw_endpoint_t)endpoint deviceName:(NSString *)deviceName {
    [self connectToEndpoint:endpoint deviceName:deviceName tvID:nil];
}

- (void)connectToEndpoint:(nw_endpoint_t)endpoint deviceName:(NSString *)deviceName tvID:(nullable NSString *)tvID {
    self.currentEndpoint = endpoint;
    self.deviceName = deviceName;

    if (self.isConnected && self.connection) {
        if (self.pairingCoordinator.pairingToken.length == 0) {
            NSLog(@"[BonjourBridge] Already securely connected to %@.", self.deviceName);
            return;
        } else {
            nw_connection_cancel(self.connection);
            self.connection = nil;
            self.isConnected = NO;
            self.pairingCoordinator.isAuthenticating = NO;
        }
    }

    if (!self.pairingCoordinator.pairingToken || self.pairingCoordinator.pairedTVRecord) {
        const char *epHost = (nw_endpoint_get_type(endpoint) == nw_endpoint_type_host) ? nw_endpoint_get_hostname(endpoint) : NULL;
        NSString *targetHost = epHost ? [NSString stringWithUTF8String:epHost] : nil;
        NSDictionary *record = [HSBTVOSKeychainStore findRecordMatchingTVID:tvID host:targetHost deviceName:deviceName];
        if (!record && self.pairingCoordinator.pairedTVRecord) {
            NSString *existingHost = self.pairingCoordinator.pairedTVRecord[@"host"];
            NSString *existingTVID = self.pairingCoordinator.pairedTVRecord[@"tvID"];
            BOOL sameTVID = (tvID.length > 0 && [existingTVID isEqualToString:tvID]);
            BOOL sameHost = (tvID.length == 0 && (targetHost.length == 0 || [existingHost isEqualToString:targetHost]));
            if (sameTVID || sameHost) {
                record = self.pairingCoordinator.pairedTVRecord;
            }
        }
        if (record && record[@"name"]) {
            self.deviceName = record[@"name"];
        }
        self.pairingCoordinator.pairedTVRecord = record;
        self.connectedTVID = record[@"tvID"];
        self.connectedPlatform = record[@"platform"];
        if (!record || [HSBTVOSKeychainStore dataFromBase64URLString:record[@"key"] ?: @""].length != 32) {
            NSLog(@"[BonjourBridge] No valid pairing record for %@ (%@); waiting for QR pairing.", deviceName ?: @"Apple TV", targetHost ?: @"unknown");
            self.isConnected = NO;
            self.pairingCoordinator.isAuthenticating = NO;
            self.pairingCoordinator.pairedTVRecord = nil;
            self.pairingCoordinator.deviceID = nil;
            self.pairingCoordinator.deviceKey = nil;
            self.currentEndpoint = nil;
            [self.heartbeatCoordinator stopReconnect];
            [[NSNotificationCenter defaultCenter] postNotificationName:HSBTVOSConnectionStateNotification
                                                                object:self
                                                              userInfo:@{HSBConnectionStateKeyState: @(nw_connection_state_cancelled), HSBConnectionStateKeyMessage: @"⚪️ 请先扫描TV端二维码完成配对"}];
            return;
        }
        self.pairingCoordinator.deviceID = record[@"deviceID"];
        self.pairingCoordinator.deviceKey = record[@"key"];
    }
    
    if (self.connection) {
        nw_connection_cancel(self.connection);
        self.connection = nil;
    }
    
    BOOL isPairingFlow = [self.pairingCoordinator isPairingTokenActive] && !self.pairingCoordinator.pairedTVRecord;
    NSString *keyString = isPairingFlow ? self.pairingCoordinator.pairingToken : self.pairingCoordinator.pairedTVRecord[@"key"];
    NSData *key = keyString ? [HSBTVOSKeychainStore dataFromBase64URLString:keyString] : nil;
    NSString *identity = isPairingFlow ? @"pairing" : self.pairingCoordinator.pairedTVRecord[@"deviceID"];
    nw_parameters_t parameters = [HSBTVOSTCPConnector createParametersWithKey:key identity:identity];
    
    self.connectionGeneration++;
    NSUInteger connectGen = self.connectionGeneration;
    self.lastConnectStartedDate = [NSDate date];
    self.connection = [self.tcpConnector createAndStartConnectionToEndpoint:endpoint parameters:parameters queue:self.queue];
    
    // 建连超时 Watchdog：对端重启或端口暂不可达时 nw_connection 可能滞留在 waiting 状态而不回调 failed
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8.0 * NSEC_PER_SEC)), self.queue, ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || strongSelf.isAppInBackground) return;
        if (strongSelf.connectionGeneration != connectGen || strongSelf.isConnected || !strongSelf.connection) return;
        NSLog(@"[BonjourBridge] Connection attempt timed out (8.0s, waiting/stalled). Retrying...");
        [strongSelf handleConnectionInterrupted];
    });
}

#pragma mark - HSBTVOSTCPConnectorDelegate

- (void)tcpConnector:(HSBTVOSTCPConnector *)connector didBecomeReadyWithConnection:(nw_connection_t)connection {
    if (self.connection != connection) return;
    NSLog(@"[BonjourBridge] TLS ready; authenticating the paired device.");
    self.pairingCoordinator.isAuthenticating = YES;
    [self.heartbeatCoordinator stopReconnect];
    [self startReceivingFromConnection:connection buffer:[NSMutableData data]];
    [self.pairingCoordinator sendRemoteHelloOnConnection:connection];
}

- (void)tcpConnector:(HSBTVOSTCPConnector *)connector didFailWithConnection:(nw_connection_t)connection error:(nullable nw_error_t)error {
    if (self.connection != connection) return;
    NSLog(@"[BonjourBridge] TVOS Connection failed: %@. Scheduling reconnect...", error);
    self.isConnected = NO;
    self.pairingCoordinator.isAuthenticating = NO;
    self.connection = nil;
    [self.heartbeatCoordinator stopHeartbeat];
    [[NSNotificationCenter defaultCenter] postNotificationName:HSBTVOSConnectionStateNotification 
                                                        object:self 
                                                      userInfo:@{HSBConnectionStateKeyState: @(nw_connection_state_failed), HSBConnectionStateKeyMessage: @"🔴 Disconnected. Reconnecting..."}];
    
    if (self.pairingCoordinator.pairingToken.length > 0 && ![self.pairingCoordinator isPairingTokenActive]) {
        [self.pairingCoordinator clearPairingSession];
        self.currentEndpoint = nil;
    }
    
    if (!self.isAppInBackground) {
        [self.heartbeatCoordinator scheduleReconnectWithDelay:0.0];
    }
}

- (void)tcpConnector:(HSBTVOSTCPConnector *)connector didCancelWithConnection:(nw_connection_t)connection {
    if (self.connection != connection) return;
    NSLog(@"[BonjourBridge] TVOS Connection cancelled.");
    self.connection = nil;
    self.isConnected = NO;
    self.lastReceivedMessageDate = nil;
    self.lastConnectStartedDate = nil;
    self.pairingCoordinator.isAuthenticating = NO;
    [self.heartbeatCoordinator stopHeartbeat];
    [[NSNotificationCenter defaultCenter] postNotificationName:HSBTVOSConnectionStateNotification 
                                                        object:self 
                                                      userInfo:@{HSBConnectionStateKeyState: @(nw_connection_state_cancelled), HSBConnectionStateKeyMessage: @"⚪️ Disconnected"}];
}

- (void)connectToPairingURL:(NSURL *)pairingURL {
    if (self.connection) {
        nw_connection_cancel(self.connection);
        self.connection = nil;
    }
    self.isConnected = NO;
    [self.pairingCoordinator handlePairingURL:pairingURL];
}

#pragma mark - HSBTVOSPairingCoordinatorDelegate

- (void)pairingCoordinator:(HSBTVOSPairingCoordinator *)coordinator didRequestConnectEndpoint:(nw_endpoint_t)endpoint deviceName:(NSString *)deviceName {
    [self connectToEndpoint:endpoint deviceName:deviceName];
}

- (void)pairingCoordinator:(HSBTVOSPairingCoordinator *)coordinator didCompleteSecurePairingWithRecord:(NSDictionary<NSString *,NSString *> *)record endpoint:(nw_endpoint_t)endpoint {
    NSString *name = self.deviceName ?: record[@"name"] ?: @"TV";
    NSString *tvID = record[@"tvID"];
    self.connectedTVID = tvID;
    self.connectedPlatform = record[@"platform"];
    NSUInteger generation = self.connectionGeneration;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.15 * NSEC_PER_SEC)), self.queue, ^{
        if (generation != weakSelf.connectionGeneration || !endpoint) return;
        [weakSelf connectToEndpoint:endpoint deviceName:name tvID:tvID];
    });
}

- (void)pairingCoordinator:(HSBTVOSPairingCoordinator *)coordinator didFailWithError:(NSString *)errorMessage {
    self.isConnected = NO;
    self.currentEndpoint = nil;
    [[NSNotificationCenter defaultCenter] postNotificationName:HSBTVOSConnectionStateNotification
                                                        object:self
                                                      userInfo:@{HSBConnectionStateKeyState: @(-1),
                                                                 HSBConnectionStateKeyMessage: errorMessage}];
}

- (void)pairingCoordinator:(HSBTVOSPairingCoordinator *)coordinator didAuthenticateConnection:(nw_connection_t)connection message:(NSString *)message {
    if (self.connection != connection || self.isConnected) return;
    self.isConnected = YES;
    self.lastReceivedMessageDate = [NSDate date];
    self.lastConnectStartedDate = nil;
    self.connectedTVID = coordinator.pairedTVRecord[@"tvID"] ?: coordinator.pairingTVID;
    self.connectedPlatform = coordinator.pairedTVRecord[@"platform"] ?: coordinator.pairingPlatform;
    [self.heartbeatCoordinator resetReconnectAttempts];
    [self.heartbeatCoordinator stopReconnect];
    [self.heartbeatCoordinator startHeartbeat];
    NSMutableDictionary *userInfo = [@{
        HSBConnectionStateKeyState: @(nw_connection_state_ready),
        HSBConnectionStateKeyMessage: message
    } mutableCopy];
    if (self.connectedTVID.length > 0) {
        userInfo[@"tvID"] = self.connectedTVID;
    }
    if (self.connectedPlatform.length > 0) {
        userInfo[@"platform"] = self.connectedPlatform;
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:HSBTVOSConnectionStateNotification
                                                        object:self
                                                      userInfo:userInfo];
}

- (void)disconnect {
    [self.heartbeatCoordinator suspendAll];
    self.connectionGeneration++;
    self.currentEndpoint = nil;
    self.deviceName = nil;
    self.connectedTVID = nil;
    self.connectedPlatform = nil;
    self.lastReceivedMessageDate = nil;
    self.lastConnectStartedDate = nil;
    [self.pairingCoordinator clearPairingSession];
    if (self.connection) {
        nw_connection_t oldConn = self.connection;
        self.connection = nil;
        nw_connection_cancel(oldConn);
    }
    self.isConnected = NO;
    [[NSNotificationCenter defaultCenter] postNotificationName:HSBTVOSConnectionStateNotification
                                                        object:self
                                                      userInfo:@{HSBConnectionStateKeyState: @(nw_connection_state_cancelled),
                                                                 HSBConnectionStateKeyMessage: @"⚪️ Disconnected"}];
}

- (void)clearPairedTVRecords {
    [HSBTVOSKeychainStore savePairedTVRecords:@[]];
    [self.pairingCoordinator clearPairingSession];
    self.pairingCoordinator.pairedTVRecord = nil;
    [self disconnect];
}

#pragma mark - Send Operations

- (void)sendAction:(NSString *)action {
    [self sendAction:action withValue:nil];
}

- (void)sendAction:(NSString *)action withValue:(nullable id)value {
    NSMutableDictionary *payload = [NSMutableDictionary dictionary];
    payload[HSBRemotePayloadKeyAction] = action;
    if (value) {
        payload[HSBRemotePayloadKeyValue] = value;
    }
    [self sendPayload:payload];
}

- (void)sendSimulateAction:(HSBRemoteSimulateAction)action {
    [self sendSimulateAction:action withParams:nil];
}

- (void)sendSimulateAction:(HSBRemoteSimulateAction)action withParams:(nullable NSDictionary *)params {
    NSMutableDictionary *payload = [NSMutableDictionary dictionary];
    payload[HSBRemotePayloadKeyAction] = action ?: HSBRemoteSimulateActionUnknown;
    if (params) {
        [payload addEntriesFromDictionary:params];
    }
    [self sendPayload:payload];
}

- (void)sendPayload:(NSDictionary *)payload {
    if (!self.connection || !self.isConnected) {
        if (!self.isAppInBackground && !self.heartbeatCoordinator.isReconnecting) {
            NSLog(@"[BonjourBridge] Attempted to send payload while offline. Triggering immediate reconnect...");
            [self triggerImmediateReconnect];
        }
        return;
    }
    
    NSError *error = nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:payload options:0 error:&error];
    if (data && data.length > 0) {
        __weak typeof(self) weakSelf = self;
        nw_connection_t curConn = self.connection;
        NSUInteger curGen = self.connectionGeneration;
        nw_connection_send(self.connection, [HSBTVOSKeychainStore createDispatchData:data], NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT, true, ^(nw_error_t sendError) {
            if (sendError) {
                NSLog(@"[BonjourBridge] sendPayload error: %@. Marking connection interrupted.", sendError);
                if (weakSelf.connection == curConn && weakSelf.connectionGeneration == curGen) {
                    dispatch_async(weakSelf.queue, ^{
                        [weakSelf handleConnectionInterrupted];
                    });
                }
            }
        });
    }
}

- (void)sendJSONConfig:(NSString *)jsonString {
    NSMutableDictionary *payload = [NSMutableDictionary dictionary];
    payload[HSBRemotePayloadKeyAction] = HSBRemoteSimulateActionUpdateHomeJson;
    payload[HSBRemotePayloadKeyPayload] = jsonString;
    [self sendPayload:payload];
}

#pragma mark - Receive Stream

- (void)startReceivingFromConnection:(nw_connection_t)connection buffer:(NSMutableData *)receiveBuffer {
    if (!connection || self.connection != connection) return;
    
    NSUInteger curGen = self.connectionGeneration;
    __weak typeof(self) weakSelf = self;
    nw_connection_receive(connection, 1, 65536, ^(dispatch_data_t content, nw_content_context_t context, bool is_complete, nw_error_t error) {
        if (content) {
            const void *buffer = NULL;
            size_t size = 0;
            dispatch_data_t contiguousContent = dispatch_data_create_map(content, &buffer, &size);
            if (contiguousContent && buffer && size > 0) {
                NSData *chunk = [NSData dataWithBytes:buffer length:size];
                if (chunk.length > HSBMaxIncomingJSONBytes ||
                    receiveBuffer.length > HSBMaxIncomingJSONBytes - chunk.length) {
                    NSLog(@"[BonjourBridge] Inbound JSON exceeded size limit; closing connection.");
                    dispatch_async(dispatch_get_main_queue(), ^{
                        if (weakSelf.connection == connection) [weakSelf disconnect];
                    });
                    return;
                }
                [receiveBuffer appendData:chunk];
                for (NSData *messageData in [HSBTVOSMessageParser extractJSONMessagesFromBuffer:receiveBuffer]) {
                    NSDictionary *json = [NSJSONSerialization JSONObjectWithData:messageData options:0 error:nil];
                    if (json && [json isKindOfClass:[NSDictionary class]]) {
                        NSString *action = json[HSBRemotePayloadKeyAction];
                        weakSelf.lastReceivedMessageDate = [NSDate date];
                        if ([action isEqualToString:@"pong"]) {
                            continue;
                        }
                        if ([action isEqualToString:@"remote_hello_ack"] ||
                            [action isEqualToString:@"remote_pairing_complete"] ||
                            [action isEqualToString:@"remote_pairing_failed"]) {
                            [weakSelf.pairingCoordinator handleSecureHandshakeResponse:json
                                                                       fromConnection:connection
                                                                      currentEndpoint:weakSelf.currentEndpoint];
                            continue;
                        }
                        if (!weakSelf.isConnected) continue;
                        
                        [HSBTVOSInboundDispatcher dispatchPayload:json fromManager:weakSelf];
                    }
                }
            }
        }
        
        if (is_complete || error) {
            if (weakSelf.connection == connection && weakSelf.connectionGeneration == curGen) {
                NSLog(@"[BonjourBridge] Receive stream ended (isComplete=%d, error=%@). Scheduling reconnect...", is_complete, error);
                dispatch_async(weakSelf.queue, ^{
                    if (weakSelf.connection == connection && weakSelf.connectionGeneration == curGen) {
                        [weakSelf handleConnectionInterrupted];
                    }
                });
            }
            return;
        }
        
        if (weakSelf.connection == connection && weakSelf.connectionGeneration == curGen) {
            [weakSelf startReceivingFromConnection:connection buffer:receiveBuffer];
        }
    });
}

@end
