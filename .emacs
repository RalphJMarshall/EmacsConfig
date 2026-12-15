;;; emacs --- Summary -*- lexical-binding: t; indent-tabs-mode: t; tab-width: 4; -*-
;;; Commentary:
;;
;; Layout of this file:
;;   1. Startup and basic behavior
;;   2. Packages and environment
;;   3. Appearance
;;   4. Editing: whitespace, spelling, keys and small commands
;;   5. Git and project navigation
;;   6. Programming languages
;;   7. Code quality: flycheck and prettier
;;   8. Customize-managed settings (keep these last)
;;
;; The initial frame size and position live in ~/.emacs.d/early-init.el.

;;; Code:

;;;; ================================================================
;;;; 1. Startup and basic behavior
;;;; ================================================================

;;; Right up front - nobody ever wants to quit The Editor
(setq confirm-kill-emacs 'yes-or-no-p)

(setq inhibit-startup-screen t)

;;; The watch tool we use to rerun tests on changes gets easily triggered
;;; by the .#yourName.file lockfiles. Since they are to prevent multi-user
;;; collisions from users on the same machine I can safely disable this.
(setq create-lockfiles nil)

(put 'upcase-region 'disabled nil)

;; Reload buffers when their files change on disk (branch switches, formatters,
;; other tools editing the same files).
(global-auto-revert-mode 1)
;; Use ripgrep for project-wide search (C-x p g, xref-find-references fallback).
(defvar xref-search-program)
(with-eval-after-load 'xref
  (setq xref-search-program 'ripgrep))

;;;; ================================================================
;;;; 2. Packages and environment
;;;; ================================================================

;; ****************************************************************
;; Managing packages
;; ****************************************************************

(require 'package)

(add-to-list 'package-archives
			 '("MELPA" . "https://melpa.org/packages/") t)
;;; package-activate-all skips parsing the (huge) MELPA archive list that
;;; package-initialize reads on every launch. use-package :ensure and the
;;; update/list commands refresh the archives themselves when they need them.
(package-activate-all)

;;; Check for updates once Emacs has been idle for a minute, not during startup.
;;; It only does anything if auto-package-update-interval (7) days have passed.
(use-package auto-package-update
  :ensure t
  :defer t
  :init (run-with-idle-timer 60 nil #'auto-package-update-maybe)
  :custom
  (auto-package-update-delete-old-versions t)
  (auto-package-update-hide-results t))

;;; ****************************************************************
;;; This magic is needed to get the path for spawned processes to work correctly
;;; ****************************************************************

(use-package exec-path-from-shell
 :if (memq window-system '(mac ns))
 :ensure t
 :defer t
 :custom
 (exec-path-from-shell-arguments nil)
 (exec-path-from-shell-variables '("PATH" "MANPATH"))
 :init
 ;; Spawning the shell takes ~0.35s, so do it once idle. This must stay ahead of
 ;; the flycheck (0.5s) and prettier (1s) idle timers, which need node on PATH.
 (run-with-idle-timer 0.1 nil #'exec-path-from-shell-initialize)
 (ns-toggle-toolbar)
 )

;;;; ================================================================
;;;; 3. Appearance
;;;; ================================================================

;;; The font and the starting theme (modus-vivendi) are Customize-managed
;;; settings; see section 8 at the end of this file. F12 flips light/dark below.

;;; Tell Emacs to skip using a tiny cursor even though I have JAWS installed
(setq-default cursor-type 'box)

;;; You always want to know where the matching paren is
(show-paren-mode 1)

;;; But you don't really need scrollbars
(scroll-bar-mode -1)

;;; No need for that new-fangled icon stuff wasting space
(tool-bar-mode 0)

(column-number-mode)
(global-display-line-numbers-mode t)

;; Some modes don't need line numbers
(dolist (mode '(term-mode-hook eshell-mode-hook))
  (add-hook mode (lambda() (display-line-numbers-mode 0))))

;;; Mode line enhancements
(use-package smart-mode-line
  :ensure t
  :init (progn
		  (setq sml/no-confirm-load-theme t)
		  ;; No sml theme: modus-vivendi already styles the sml faces with good
		  ;; contrast. (sml's own 'dark theme uses gray/orange at ~2:1 on this
		  ;; modeline, and a theme set after sml/setup is ignored anyway.)
		  (setq sml/theme nil)
		  (sml/setup)))

;;; F12 flips between the dark theme (modus-vivendi) and its light twin
;;; (modus-operandi), both built in. The choice is not saved: Emacs starts dark.
(defun toggle-light-dark-theme ()
  "Switch between the modus-vivendi (dark) and modus-operandi (light) themes."
  (interactive)
  (let ((going-light (memq 'modus-vivendi custom-enabled-themes)))
	(mapc #'disable-theme (copy-sequence custom-enabled-themes))
	(load-theme (if going-light 'modus-operandi 'modus-vivendi) t)
	(message "Theme: %s"
			 (if going-light "modus-operandi (light)" "modus-vivendi (dark)"))))

(global-set-key (kbd "<f12>") #'toggle-light-dark-theme)

;;;; ================================================================
;;;; 4. Editing: whitespace, spelling, keys and small commands
;;;; ================================================================

;;; ****************************************************************
;;; Whitespace
;;; ****************************************************************
;; Clean up whitespace on save, in whichever buffers whitespace-mode is on.
;; Skipped in Markdown, where trailing spaces mean something (two of them
;; make a line break).
(defun whitespace-cleanup-before-save ()
  "Run `whitespace-cleanup' unless the buffer is a Markdown one."
  (unless (derived-mode-p 'markdown-mode)
	(whitespace-cleanup)))
(defun whitespace-enable-cleanup-on-save ()
  "Clean up whitespace on save in this buffer only."
  (add-hook 'before-save-hook #'whitespace-cleanup-before-save nil t))

(use-package whitespace
 :ensure t

 :init
 (add-hook 'whitespace-mode-hook #'whitespace-enable-cleanup-on-save)
 (global-whitespace-mode t)

 :custom
 (indent-tabs-mode t)
 (c-basic-offset 4)
 (tab-width 4)
 (standard-indent 4)
 ;; CI requires every file to end with a newline; add one on save if missing.
 (require-final-newline t)

 (whitespace-line-column 132)
 (whitespace-style
  '(face empty newline newline-mark space-after-tab space-before-tab trailing))
)

;;; ****************************************************************
;;; Spell checking
;;; ****************************************************************

;; Spell checking (see https://www.tenderisthebyte.com/blog/2019/06/09/spell-checking-emacs/)
(dolist (hook '(text-mode-hook))
  (add-hook hook (lambda () (flyspell-mode 1))))
;; In code, only check comments and strings
(add-hook 'prog-mode-hook #'flyspell-prog-mode)
(defvar flyspell-mouse-map)
(declare-function flyspell-correct-word "flyspell")
(with-eval-after-load 'flyspell
  (define-key flyspell-mouse-map [down-mouse-3] #'flyspell-correct-word)
  (define-key flyspell-mouse-map [mouse-3] #'undefined))

;;; ****************************************************************
;;; Keybindings and small commands
;;; ****************************************************************

(global-set-key (kbd "C-x x") 'next-error)
(global-set-key (kbd "C-;") 'comment-region)
(global-set-key (kbd "C-x j") 'join-line)
(global-set-key (kbd "C-c v") 'browse-url-of-file)

(defun delete-to-next-uppercase ()
  "Delete from point to the next uppercase letter."
  (interactive)
  (save-excursion
	(let ((start (point))
		  end
		  (cfs case-fold-search))
	  (setq case-fold-search nil)
	  (setq end (search-forward-regexp "[A-Z]" (line-end-position) t))
	  (if (numberp end)
		  (delete-region start (1- end))
		)
	  (setq case-fold-search cfs)
	  )))

(global-set-key (kbd "C-c c") 'delete-to-next-uppercase)

(defun open-index-html ()
  "Open the index.html file for local httpd."
 (interactive)
 (find-file "/opt/homebrew/var/www/oasis/data.json"))

;;; ****************************************************************
;;; Fun
;;; ****************************************************************

;;; C-c x opens the latest xkcd. In the comic buffer: r = random, left/right =
;;; previous/next, t = show the alt text in the echo area (screen-reader
;;; friendly, and often the punchline), o = open in browser, e = explainxkcd,
;;; q = quit. Comics are cached in ~/.emacs.d/xkcd/.
(use-package xkcd
  :ensure t
  :defer t
  :bind ("C-c x" . xkcd))

;;;; ================================================================
;;;; 5. Git and project navigation
;;;; ================================================================

;;; Git merge conflict navigation
(require 'vc)
(declare-function smerge-next "smerge-mode")

(defun smerge-next-safe ()
  "Return t on success, nil otherwise."
  (ignore-errors (not (smerge-next))))

(defun next-conflict ()
 "Jump to the next git conflict."
  (interactive)
  (when (not (smerge-next-safe))
	(vc-find-conflicted-file)
	;; At this point, the caret will only be at a conflict marker if the file did not
	;; correspond to an opened buffer. Otherwise, we need to jump to a marker explicitly.
	(unless (looking-at "^<<<<<<<")
	  (let ((prev-pos (point)))
		(goto-char (point-min))
		(unless (smerge-next-safe)
		  (goto-char prev-pos)
		  (message "No conflicts found"))))))

;;; ****************************************************************
;;; File cache
;;; ****************************************************************

(defun flatten-list (l)
  "Flatten a nested list L."
 (cond
  ((null l) nil)
  ((atom l) (list l))
  (t (append (flatten-list (car l)) (flatten-list (cdr l))))
  )
 )

(defun add-src-and-test (path)
  "Add /src and /test to the given PATH."
 (list (concat path "/src") (concat path "/test")))

(defconst gh-enterprise-root "~/A11Y/gh-enterprise/")
(defconst graiai-root (concat gh-enterprise-root "graiai/"))
(defconst graiai-proj (concat graiai-root "libs/graiai"))
(defconst graiai-i18n-proj (concat graiai-root "libs/graiai-i18n"))
(defconst perseus-proj (concat graiai-root "apps/perseus"))
(defconst orion-proj (concat graiai-root "apps/orion"))
(defconst sample-docs-proj (concat graiai-root "apps/sample-docs"))
(defconst studio-commons (concat gh-enterprise-root "viya-studio-commons-ui/packages/gojs"))

(defconst graiai-dirs
  (flatten-list
   (list
	(mapcar #'add-src-and-test
			(list graiai-proj perseus-proj orion-proj))
	(concat graiai-i18n-proj "/test")
	(concat sample-docs-proj "/src")))
  "Directories with source for Graiai, Perseus, Orion, and the tutorials.")

(defconst studio-dirs (list studio-commons))

(defconst interesting-dirs
  (flatten-list
   (list studio-dirs graiai-dirs))
  "All source directories scanned by the filecache code.")

(require 'time-stamp)

(defun load-cache ()
 "Load the directory cache."
 (interactive)

 ;; Chicken and egg - does not exist the first time
 ;; through because we have not loaded the cache code yet
 (if (functionp 'file-cache-clear-cache)
	 (progn
	(message "Clearing file cache...")
	(file-cache-clear-cache)))

 (message "Loading file cache...")
 (dolist (d interesting-dirs)
   (message "%s: Processing %s" (time-stamp-string) d)
   (if (file-directory-p d)
	(file-cache-add-directory-using-find d)
	 (message "Directory not found %s" d)))
 (message "Done with file cache")
 )

(use-package filecache
  :defer t
  :init
  (run-with-idle-timer 5 nil
					   (lambda ()
						 (require 'filecache)
						 (load-cache)))
  :config
  (define-key minibuffer-local-map [backtab] 'file-cache-minibuffer-complete)
  )

;;;; ================================================================
;;;; 6. Programming languages
;;;; ================================================================

;;; ****************************************************************
;;; Tree-sitter
;;; ****************************************************************

(defvar treesit-language-source-alist)
(with-eval-after-load 'treesit
  (setq treesit-language-source-alist
		'((typescript "https://github.com/tree-sitter/tree-sitter-typescript"
					  "master" "typescript/src")
		  (tsx "https://github.com/tree-sitter/tree-sitter-typescript"
			   "master" "tsx/src")
		  (javascript "https://github.com/tree-sitter/tree-sitter-javascript"
					  "v0.23.1" "src")
		  (json "https://github.com/tree-sitter/tree-sitter-json" "v0.24.8")
		  (css "https://github.com/tree-sitter/tree-sitter-css" "v0.23.0"))))

;;; Use the tree-sitter modes for JavaScript. JSON and CSS are routed by file
;;; extension further down (CSS that way so .less files stay in plain css-mode).
(add-to-list 'major-mode-remap-alist '(js-mode . js-ts-mode))
(add-to-list 'major-mode-remap-alist '(javascript-mode . js-ts-mode))

;;; ****************************************************************
;;; JavaScript and TypeScript
;;; ****************************************************************

(use-package typescript-ts-mode
 :mode (("\\.ts\\'" . typescript-ts-mode)
		("\\.tsx\\'" . tsx-ts-mode))
 ;; Eglot (built in) talks to typescript-language-server for definitions,
 ;; references, rename, completion and type errors.
 ;;
 ;; How to use it: https://www.gnu.org/software/emacs/manual/html_node/eglot/index.html
 ;; (also available in Emacs with C-h i m eglot RET).
 ;;
 ;; Needs: npm install -g typescript-language-server typescript
 ;; (installed under the active nvm Node version; reinstall after switching).
 ;; Starts on the first command in a .ts/.tsx buffer.
 ;; Handy keys: M-. definition, M-, back, M-? references; M-x eglot-rename,
 ;; eglot-code-actions, eglot-shutdown.
 :hook ((typescript-ts-mode tsx-ts-mode) . eglot-ensure))

;;; js-mode is built in and covers .js/.jsx; add the module extensions too.
(use-package js
  :mode ("\\.[cm]js\\'" . js-mode))

;;; ****************************************************************
;;; JSON
;;; ****************************************************************

;;; The built-in tree-sitter mode handles JSON (the json-mode package was
;;; removed). The ESLint and Gherkin lint configs are JSON too.
(add-to-list 'auto-mode-alist
			 '("\\.\\(json\\|eslintrc\\|gherkin-lintrc\\)\\'" . json-ts-mode))

;;; ****************************************************************
;;; HTML and CSS
;;; ****************************************************************

(use-package css-mode
 :ensure t
 :mode (("\\.less\\'" . css-mode)
		("\\.css\\'" . css-ts-mode))
 )

;;; web-mode also handles Handlebars (.hbs) through its "handlebars" engine.
(use-package web-mode
 :ensure t
 :mode ("\\.html?\\'" "\\.hbs\\'")
 )

(add-to-list 'auto-mode-alist '("\\.gtml\\'" . nxml-mode))

;;; ****************************************************************
;;; Markdown
;;; ****************************************************************

(use-package markdown-mode
 :ensure t
 :defer t)

(setq markdown-command "/opt/homebrew/bin/pandoc")

;;; ****************************************************************
;;; Gherkin
;;; ****************************************************************

(use-package feature-mode
  :ensure t
  :mode "\\.feature\\'")

;;; ****************************************************************
;;; Gradle
;;; ****************************************************************

;;; gradle-mode is a global minor mode (C-c C-g ... runs Gradle tasks from any
;;; buffer). It reads `executable-find "gradle"' when it loads, so enable it
;;; after exec-path-from-shell has fixed up PATH (0.1s idle).
(use-package gradle-mode
  :ensure t
  :defer t
  :init (run-with-idle-timer 1.5 nil #'gradle-mode))

;;;; ================================================================
;;;; 7. Code quality: flycheck and prettier
;;;; ================================================================

;;; ****************************************************************
;;; Flycheck and lint
;;; ****************************************************************

;; There is no global eslint (the old /usr/local/bin/eslint symlink was
;; dangling), so use the nearest project's node_modules/.bin/eslint.
(defun local-eslint-for-flycheck ()
  "Use the project-local eslint for this buffer, if there is one."
  (let* ((root (and buffer-file-name
					(locate-dominating-file buffer-file-name
											"node_modules/.bin/eslint")))
		 (eslint (and root (expand-file-name "node_modules/.bin/eslint" root))))
	(when eslint
	  (setq-local flycheck-javascript-eslint-executable eslint))))

(use-package flycheck
			 :ensure t

			 :defer t

			 :init
			 ;; Start once Emacs is idle after startup, to keep it off the init path
			 (run-with-idle-timer 0.5 nil #'global-flycheck-mode)
			 (setq flycheck-check-syntax-automatically '(save mode-enabled))

		 :custom
		 (flycheck-checker-error-threshold 500)
		 ;; Keep the echo-area message too (readable by assistive technology)
		 (flycheck-annotate-suppress-echo nil)

		 :custom-face
		 (flycheck-color-mode-line-error-face
			((t
		(:inherit flycheck-fringe-error
				:background "red"
				:foreground "black"
				:weight normal))))
		 (flycheck-color-mode-line-warning-face
			((t
		(:inherit flycheck-fringe-warning
				:background "orange"
				:foreground "black"
				:weight normal))))

			 :config
		 (add-hook 'flycheck-mode-hook #'local-eslint-for-flycheck)
		 (setq-default flycheck-disabled-checkers
				 (append flycheck-disabled-checkers '(javascript-jshint)))
		 :hook ((flycheck-mode . flycheck-color-mode-line-mode)
				(flycheck-mode . flycheck-annotate-mode))
			 )

(use-package flycheck-color-mode-line
 :ensure t
 :defer t)

;;; ****************************************************************
;;; Prettier (format on save)
;;; ****************************************************************

;; Only format on save in projects that ship their own prettier, so repos that
;; don't use it are never reformatted. Skip .hbs: web-mode would make Prettier
;; use its HTML parser, which does not understand Handlebars syntax.
(declare-function prettier--in-node-modules-p "prettier")
(declare-function prettier--guess-js-ish "prettier")
(defvar prettier-major-mode-parsers)
(defvar prettier-mode-ignore-buffer-function)
(defun prettier-ignore-without-local-prettier ()
  "Non-nil if prettier-mode should stay off for the current buffer."
  (or (prettier--in-node-modules-p)
      (not buffer-file-name)
      (string-match-p "\\.hbs\\'" buffer-file-name)
      (not (locate-dominating-file buffer-file-name
                                   "node_modules/.bin/prettier"))))

(use-package prettier
  :ensure t
  :defer t
  :init (run-with-idle-timer 1 nil #'global-prettier-mode)
  :config
  ;; Prettier's mode table only knows the classic modes, so tell it about the
  ;; tree-sitter ones (TypeScript, JavaScript, JSON, CSS).
  (add-to-list 'prettier-major-mode-parsers
			   '(typescript-ts-mode . (typescript babel-ts)))
  (add-to-list 'prettier-major-mode-parsers
			   '(tsx-ts-mode . (typescript babel-ts)))
  (add-to-list 'prettier-major-mode-parsers
			   (cons 'js-ts-mode #'prettier--guess-js-ish))
  (add-to-list 'prettier-major-mode-parsers
			   (cons 'json-ts-mode
					 (alist-get 'json-mode prettier-major-mode-parsers)))
  (add-to-list 'prettier-major-mode-parsers '(css-ts-mode . (css)))
  (setq prettier-mode-ignore-buffer-function
		#'prettier-ignore-without-local-prettier))

;;;; ================================================================
;;;; 8. Customize-managed settings (keep these last)
;;;; ================================================================

;; Another good choice for font is Fira Code
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(default ((t (:inherit nil :extend nil :stipple nil :inverse-video nil :box nil :strike-through nil :overline nil :underline nil :slant normal :weight regular :height 140 :width expanded :foundry "nil" :family "Monoid")))))

(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(column-number-mode t)
 '(custom-enabled-themes '(modus-vivendi))
 '(custom-safe-themes
   '("fee7287586b17efbfda432f05539b58e86e059e78006ce9237b8732fde991b4c"
	 "524fa911b70d6b94d71585c9f0c5966fe85fb3a9ddd635362bfabd1a7981a307"
	 "a27c00821ccfd5a78b01e4f35dc056706dd9ede09a8b90c6955ae6a390eb1c1e"
	 default))
 '(org-agenda-files '("~/A11Y/vpat-manager/foo.org"))
 '(package-selected-packages
   '(auto-package-update exec-path-from-shell feature-mode flycheck
						 flycheck-color-mode-line gradle-mode
						 markdown-mode prettier
						 smart-mode-line typescript-mode web-mode xkcd))
 '(split-height-threshold 40)
 '(tool-bar-mode nil)
 '(warning-suppress-types '((use-package) (use-package) (use-package))))

;;; ****************************************************************
;;; MCP: End of Line
;;; ****************************************************************

(provide '.emacs)
;;; .emacs ends here
