import Foundation

/// JavaScript injected into the Messenger page. It reports the document title
/// (e.g. `"(3) Messenger | Facebook"`) to native code, which derives both the
/// Dock unread badge and new-message notifications from the unread count.
///
/// The title is the one signal that's reliable regardless of how Meta delivers
/// a message (page Notification API, Service Worker push, realtime socket), so
/// the native side keys everything off it.
enum JSBridge {
    static var script: String {
        """
        (function () {
          var H = window.webkit && window.webkit.messageHandlers
                  && window.webkit.messageHandlers.\(AppConfig.messageHandlerName);
          if (!H) return;
          function report() {
            try { H.postMessage({ type: 'title', title: document.title || '' }); } catch (e) {}
          }
          try {
            var titleEl = document.querySelector('title');
            if (titleEl) new MutationObserver(report).observe(titleEl, { childList: true });
          } catch (e) {}
          setInterval(report, 3000);
          report();
        })();
        """
    }
}
