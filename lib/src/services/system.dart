part of 'adapter_service.dart';

typedef ZegoPluginAdapterMessageHandler = Function(
  AppLifecycleState appLifecycleState,
);

/// @nodoc
mixin ZegoSystemService {
  final _messageHandlerNotifier = ValueNotifier<AppLifecycleState>(
    AppLifecycleState.resumed,
  );
  final List<ZegoPluginAdapterMessageHandler> _messageHandlers = [];

  /// init
  void initSystemService() {
    ZegoAdapterLoggerService.logInfo(
      'init system service',
      tag: 'adapter',
      subTag: 'system service',
    );

    /// Due to the fact that SystemChannels.lifecycle.setMessageHandler
    /// can only be listened to once in the entire app,
    /// if you also want to listen to this event,
    /// please use ZegoUIKit().adapterService().registerMessageHandler
    /// or ZegoPluginAdapter().service().registerMessageHandler to listen.
    SystemChannels.lifecycle.setMessageHandler((stateString) async {
      ZegoAdapterLoggerService.logInfo(
        'SystemChannels.lifecycle.MessageHandler, $stateString',
        tag: 'adapter',
        subTag: 'system service',
      );

      final appLifecycleState = _parseStateFromString(stateString ?? '');
      ZegoAdapterLoggerService.logInfo(
        'app lifecycle state:$appLifecycleState',
        tag: 'adapter',
        subTag: 'system service',
      );
      // FIX (Hi-G fork): the upstream code called
      // `handleAppLifecycleStateChanged(appLifecycleState)` directly with the
      // raw state. The framework's own lifecycle handler (which this
      // setMessageHandler replaces) synthesizes the intermediate states
      // (e.g. inactive -> hidden -> paused); skipping them trips the debug
      // assert in AppLifecycleListener: "Invalid state transition from
      // AppLifecycleState.inactive to AppLifecycleState.paused". Replicate
      // ServicesBinding._generateStateTransitions and dispatch each step.
      for (final stateChange in _generateStateTransitions(
        WidgetsBinding.instance.lifecycleState,
        appLifecycleState,
      )) {
        WidgetsBinding.instance.handleAppLifecycleStateChanged(stateChange);
        SystemChrome.handleAppLifecycleStateChanged(stateChange);
      }

      for (var messageHandler in _messageHandlers) {
        messageHandler.call(appLifecycleState);
      }
      _messageHandlerNotifier.value = appLifecycleState;

      return null;
    });
  }

  /// Due to the fact that SystemChannels.lifecycle.setMessageHandler
  /// can only be listened to once in the entire app,
  /// if you also want to listen to this event,
  /// please use ZegoUIKit().adapterService().registerMessageHandler
  /// or ZegoPluginAdapter().service().registerMessageHandler to listen.
  void registerMessageHandler(ZegoPluginAdapterMessageHandler handler) {
    ZegoAdapterLoggerService.logInfo(
      'register message handler:${handler.hashCode}',
      tag: 'adapter',
      subTag: 'system service',
    );

    _messageHandlers.add(handler);
  }

  /// unregister
  void unregisterMessageHandler(ZegoPluginAdapterMessageHandler handler) {
    ZegoAdapterLoggerService.logInfo(
      'unregister message handler:${handler.hashCode}',
      tag: 'adapter',
      subTag: 'system service',
    );

    _messageHandlers.remove(handler);
  }

  /// get microphone state notifier
  ValueNotifier<AppLifecycleState> getMessageHandlerNotifier() {
    return _messageHandlerNotifier;
  }

  AppLifecycleState _parseStateFromString(String state) {
    var values = <String, AppLifecycleState>{};
    for (var appLifecycleState in AppLifecycleState.values) {
      values[appLifecycleState.toString()] = appLifecycleState;
    }

    return values[state] ?? AppLifecycleState.resumed;
  }

  /// Copy of `ServicesBinding._generateStateTransitions` (Flutter SDK,
  /// services/binding.dart): walks the AppLifecycleState order so every
  /// dispatched transition is one the framework considers legal.
  List<AppLifecycleState> _generateStateTransitions(
    AppLifecycleState? previousState,
    AppLifecycleState state,
  ) {
    if (previousState == state) {
      return const <AppLifecycleState>[];
    }
    final stateChanges = <AppLifecycleState>[];
    if (previousState == null) {
      // If there was no previous state, just jump directly to the new state.
      stateChanges.add(state);
    } else {
      final previousStateIndex =
          AppLifecycleState.values.indexOf(previousState);
      final stateIndex = AppLifecycleState.values.indexOf(state);
      if (state == AppLifecycleState.detached) {
        for (var i = previousStateIndex + 1;
            i < AppLifecycleState.values.length;
            ++i) {
          stateChanges.add(AppLifecycleState.values[i]);
        }
        if (!stateChanges.contains(AppLifecycleState.detached)) {
          stateChanges.add(AppLifecycleState.detached);
        }
      } else if (previousStateIndex > stateIndex) {
        for (var i = stateIndex; i < previousStateIndex; ++i) {
          stateChanges.insert(0, AppLifecycleState.values[i]);
        }
      } else {
        for (var i = previousStateIndex + 1; i <= stateIndex; ++i) {
          stateChanges.add(AppLifecycleState.values[i]);
        }
      }
    }
    return stateChanges;
  }
}
