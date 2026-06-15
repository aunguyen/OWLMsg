import Foundation

/// JavaScript injected into the Messenger page to bridge web behaviour to native:
/// it reports the unread count (from the title) and forwards web notifications so
/// the app can raise native toasts.
enum JSBridge {
    static var script: String {
        """
        (function () {
          var H = window.webkit && window.webkit.messageHandlers
                  && window.webkit.messageHandlers.\(AppConfig.messageHandlerName);
          if (!H) return;
          function send(m) { try { H.postMessage(m); } catch (e) {} }

          // --- Unread count from document.title, e.g. "(3) Messenger | Facebook"
          function reportTitle() { send({ type: 'title', title: document.title || '' }); }
          try {
            var titleEl = document.querySelector('title');
            if (titleEl) new MutationObserver(reportTitle).observe(titleEl, { childList: true });
          } catch (e) {}
          setInterval(reportTitle, 3000);
          reportTitle();

          // --- Best-effort: forward web Notifications to native toasts.
          // (Modern Messenger may use Service Worker push instead; the badge above
          //  is the dependable signal. This catches the classic path when present.)
          try {
            if (window.Notification) {
              var Native = window.Notification;
              var Wrapped = function (title, opts) {
                opts = opts || {};
                send({ type: 'notification', title: String(title || ''), body: String(opts.body || '') });
                try { return new Native(title, opts); } catch (e) { return { close: function () {} }; }
              };
              Wrapped.permission = 'granted';
              Wrapped.requestPermission = function (cb) {
                var p = Promise.resolve('granted');
                if (cb) cb('granted');
                return p;
              };
              try { Object.defineProperty(window, 'Notification', { value: Wrapped, configurable: true }); } catch (e) {}
            }
          } catch (e) {}
        })();
        """
    }
}
