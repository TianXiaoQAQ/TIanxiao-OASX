part of 'script_log_browser_controller.dart';

extension ScriptLogBrowserInfoX on ScriptLogBrowserController {
  /// Loads latest log window and starts live stream.
  Future<void> refreshLatest() async {
    final requestId = ++revision;
    _infoLoadRequestId = requestId;
    infoLoading.value = true;
    infoError.value = '';
    await stopStream();
    try {
      final window = await ApiClient().getScriptLogWindow(
        scriptName,
        limitLines: kAutoScrollLogWindowLineLimit,
      );
      if (!isInfoLoadActive(requestId)) {
        return;
      }
      applyFreshWindow(window);
      _shouldRefreshLatestOnInfoResume = false;
      syncWindowLimitForMode();
      infoLoading.value = false;
      unawaited(startStream(requestId));
      syncBottomAfterFrame();
    } catch (error) {
      if (!isInfoLoadActive(requestId)) {
        return;
      }
      infoLoading.value = false;
      final errText = error.toString();
      if (errText.contains('404')) {
        // 半闭源/旧版后端无 /logs/* 接口，自动切换为 WebSocket 实时纯文本日志模式
        wsFallbackMode = true;
        reachedStart = true;
        olderCursor = null;
        infoError.value = '';
        streamStatus.value = ScriptLogStreamStatus.connected;
        syncBottomAfterFrame();
      } else {
        infoError.value = errText;
        streamStatus.value = ScriptLogStreamStatus.error;
      }
    } finally {
      if (_infoLoadRequestId == requestId) {
        _infoLoadRequestId = 0;
      }
    }
  }

  /// Loads older lines before the current first line.
  Future<void> prefetchOlder() async {
    if (wsFallbackMode) {
      return;
    }
    final cursor = olderCursor;
    if (cursor == null || cursor.isEmpty || reachedStart) {
      return;
    }
    if (olderLoading.value || infoLoading.value) {
      return;
    }
    final requestId = revision;
    _olderLoadRequestId = requestId;
    olderLoading.value = true;
    try {
      final window = await ApiClient().getScriptLogWindow(
        scriptName,
        cursor: cursor,
        limitLines: kAutoScrollLogWindowLineLimit,
      );
      if (isOlderLoadActive(requestId)) {
        prependOlderWindow(window);
        syncWindowLimitForMode();
        trimToLiveWindow();
      }
    } catch (error) {
      if (isOlderLoadActive(requestId)) {
        infoError.value = error.toString();
      }
    } finally {
      if (isOlderLoadActive(requestId)) {
        olderLoading.value = false;
      }
      if (_olderLoadRequestId == requestId) {
        _olderLoadRequestId = 0;
      }
    }
  }

  /// Copies info lines to clipboard.
  void copyInfoLogs() {
    copyText(infoLogText);
  }

  /// Starts the live stream without replacing the current visible window.
  Future<void> resumeLiveStream() async {
    if (wsFallbackMode) {
      streamStatus.value = ScriptLogStreamStatus.connected;
      return;
    }
    final requestId = ++revision;
    await stopStream();
    unawaited(startStream(requestId));
  }

  /// Restores the saved manual position.
  void restoreManualPosition() {
    if (savedScrollOffset <= 0) {
      return;
    }
    restoreScrollOffset?.call(savedScrollOffset);
  }

  /// Schedules a bottom follow after the current frame.
  void syncBottomAfterFrame() {
    if (_bottomSyncQueued) {
      return;
    }
    _bottomSyncQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bottomSyncQueued = false;
      scrollToBottom?.call();
    });
  }
}
