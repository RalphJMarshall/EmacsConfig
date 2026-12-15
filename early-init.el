;;; early-init.el --- Settings needed before the first frame exists  -*- lexical-binding: t; -*-

;;; Commentary:
;; Emacs reads this file before it creates the first frame.  Sizing and
;; positioning that frame here, instead of resizing it from ~/.emacs after
;; startup, avoids a visible resize and an extra redisplay.

;;; Code:

;; Window size and position, based on experimentation with my current monitor.
;; Top-left of the first display; macOS trims the height to fit under the menu bar.
(setq default-frame-alist
      '((width . (text-pixels . 1899))
        (height . (text-pixels . 930))
        (left . 0)
        (top . 0)))

;; Don't resize the frame implicitly when fonts, menu bar, etc. change.
(setq frame-inhibit-implied-resize t)

(provide 'early-init)
;;; early-init.el ends here
