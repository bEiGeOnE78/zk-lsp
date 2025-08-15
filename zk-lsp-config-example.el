;;; zk-lsp-config-example.el --- Example use-package configuration for zk-lsp -*- lexical-binding: t; -*-

;; Copyright (C) 2025

;;; Commentary:

;; This file provides example configurations for integrating zk-lsp.el into
;; your Emacs setup using use-package. Choose the configuration that best
;; matches your needs and customization preferences.

;;; Code:

;;;; Basic Configuration

;; Minimal setup with default settings
(use-package zk-lsp
  :load-path "~/path/to/zk-lsp.el"  ; Adjust path as needed
  :after lsp-mode
  :hook (markdown-mode . lsp-deferred)
  :config
  (setq zk-auto-index-after-save t
        zk-completion-use-fido t))

;;;; Enhanced Configuration

;; Full-featured setup with optimizations and custom keybindings
(use-package zk-lsp
  :load-path "~/path/to/zk-lsp.el"
  :after lsp-mode
  :hook ((markdown-mode . lsp-deferred)
         (gfm-mode . lsp-deferred))
  :bind (:map markdown-mode-map
         ("C-c l z" . zk-lsp-command-map))
  :custom
  (zk-lsp-server-command '("zk" "lsp" "--log" "/tmp/zk-lsp.log"))
  (zk-auto-index-after-save t)
  (zk-completion-use-fido t)
  :config
  ;; Optimize LSP for zk
  (with-eval-after-load 'lsp-mode
    ;; Enable completion and hover
    (setq lsp-completion-enable t
          lsp-eldoc-enable-hover t)
    
    ;; Optimize for large notebooks
    (setq lsp-idle-delay 0.5
          lsp-completion-show-detail t
          lsp-completion-show-kind t))
  
  ;; Custom functions for workflow enhancement
  (defun my/zk-daily-note ()
    "Create or open today's daily note."
    (interactive)
    (let ((title (format-time-string "Daily Note - %Y-%m-%d")))
      (zk-new title)))
  
  (defun my/zk-quick-capture ()
    "Quickly capture a thought in a new note."
    (interactive)
    (let* ((thought (read-string "Quick thought: "))
           (title (if (> (length thought) 50)
                      (concat (substring thought 0 47) "...")
                    thought)))
      (zk-new title thought)))
  
  ;; Additional keybindings
  (bind-keys :map zk-lsp-command-map
             ("d" . my/zk-daily-note)
             ("q" . my/zk-quick-capture)))

;;;; Performance-Optimized Configuration

;; Configuration optimized for large notebooks (1000+ notes)
(use-package zk-lsp
  :load-path "~/path/to/zk-lsp.el"
  :after lsp-mode
  :hook (markdown-mode . lsp-deferred)
  :custom
  (zk-lsp-server-command '("zk" "lsp"))
  (zk-auto-index-after-save nil)  ; Disable auto-indexing for performance
  :config
  ;; LSP performance optimizations
  (with-eval-after-load 'lsp-mode
    (setq lsp-idle-delay 1.0              ; Reduce server calls
          lsp-completion-provider :none    ; Disable if too slow
          lsp-diagnostics-provider :none   ; Disable if too slow
          lsp-eldoc-enable-hover nil))     ; Disable if too slow
  
  ;; Manual indexing function
  (defun my/zk-index-notebook ()
    "Manually index the current notebook."
    (interactive)
    (message "Indexing notebook...")
    (zk-index t))  ; Force index
  
  ;; Performance monitoring
  (defun my/zk-lsp-status ()
    "Show LSP server status and performance info."
    (interactive)
    (message "LSP workspaces: %d" (length (lsp-workspaces))))
  
  (bind-keys :map zk-lsp-command-map
             ("I" . my/zk-index-notebook)
             ("s" . my/zk-lsp-status)))

;;;; Integration with Other Packages

;; Configuration integrating zk-lsp with popular Emacs packages
(use-package zk-lsp
  :load-path "~/path/to/zk-lsp.el"
  :after lsp-mode
  :hook (markdown-mode . lsp-deferred)
  :bind (("C-c n" . my/zk-hydra/body))  ; Global keybinding for zk
  :config
  ;; Integration with org-mode
  (defun my/zk-note-to-org-link ()
    "Convert zk note at point to org-mode link."
    (interactive)
    (when-let ((note-path (thing-at-point 'filename)))
      (kill-new (format "[[file:%s][%s]]" note-path 
                        (file-name-base note-path)))))
  
  ;; Integration with project.el
  (defun my/zk-project-notes ()
    "List notes in current project's zk notebook."
    (interactive)
    (when-let ((project-root (project-root (project-current))))
      (let ((default-directory project-root))
        (zk-list))))
  
  ;; Hydra menu for quick access (requires hydra package)
  (defhydra my/zk-hydra (:color blue :hint nil)
    "
    ^Create^      ^Browse^     ^Tools^
    ^^^^^^^^---------------------------------
    _n_: new      _l_: list    _i_: index
    _d_: daily    _t_: tags    _s_: status
    _q_: quick    _k_: link    
    "
    ("n" zk-new)
    ("d" my/zk-daily-note)
    ("q" my/zk-quick-capture)
    ("l" zk-list)
    ("t" zk-tag-list)
    ("k" zk-link)
    ("i" zk-index)
    ("s" my/zk-lsp-status))
  
  ;; Integration with consult (if available)
  (when (featurep 'consult)
    (defun my/zk-consult-notes ()
      "Use consult to search and open zk notes."
      (interactive)
      (zk-list)))  ; This could be enhanced with consult integration
  
  ;; Integration with which-key (if available)
  (when (featurep 'which-key)
    (which-key-add-key-based-replacements
      "C-c l z" "zk commands"
      "C-c l z i" "index notebook"
      "C-c l z n" "new note"
      "C-c l z l" "list notes"
      "C-c l z t" "list tags"
      "C-c l z k" "insert link")))

;;;; Minimal Configuration for Testing

;; Lightweight configuration for testing or slow systems
(use-package zk-lsp
  :load-path "~/path/to/zk-lsp.el"
  :defer t
  :commands (zk-index zk-new zk-list zk-tag-list zk-link)
  :custom
  (zk-auto-index-after-save nil)
  :config
  ;; Disable expensive LSP features
  (with-eval-after-load 'lsp-mode
    (setq lsp-completion-enable nil
          lsp-diagnostics-provider :none
          lsp-eldoc-enable-hover nil))
  
  ;; Simple keybindings
  (global-set-key (kbd "C-c z i") #'zk-index)
  (global-set-key (kbd "C-c z n") #'zk-new)
  (global-set-key (kbd "C-c z l") #'zk-list))

;;;; Multi-Notebook Configuration

;; Configuration for managing multiple zk notebooks
(use-package zk-lsp
  :load-path "~/path/to/zk-lsp.el"
  :after lsp-mode
  :hook (markdown-mode . lsp-deferred)
  :custom
  (zk-auto-index-after-save t)
  :config
  ;; Define notebook locations
  (defvar my/zk-notebooks
    '(("personal" . "~/notes/personal")
      ("work" . "~/notes/work")
      ("research" . "~/notes/research"))
    "Alist of notebook names and paths.")
  
  ;; Switch between notebooks
  (defun my/zk-switch-notebook ()
    "Switch to a different zk notebook."
    (interactive)
    (let* ((notebooks (mapcar #'car my/zk-notebooks))
           (choice (completing-read "Switch to notebook: " notebooks nil t))
           (path (cdr (assoc choice my/zk-notebooks))))
      (when path
        (find-file path)
        (message "Switched to %s notebook at %s" choice path))))
  
  ;; Create note in specific notebook
  (defun my/zk-new-in-notebook ()
    "Create a new note in a specific notebook."
    (interactive)
    (let* ((notebooks (mapcar #'car my/zk-notebooks))
           (choice (completing-read "Notebook: " notebooks nil t))
           (path (cdr (assoc choice my/zk-notebooks)))
           (title (read-string "Note title: ")))
      (when (and path title)
        (let ((default-directory path))
          (zk-new title)))))
  
  ;; Enhanced command map
  (define-key zk-lsp-command-map (kbd "w") #'my/zk-switch-notebook)
  (define-key zk-lsp-command-map (kbd "N") #'my/zk-new-in-notebook))

;;;; Configuration with Error Handling

;; Robust configuration with comprehensive error handling
(use-package zk-lsp
  :load-path "~/path/to/zk-lsp.el"
  :after lsp-mode
  :hook (markdown-mode . my/zk-setup-with-error-handling)
  :config
  (defun my/zk-setup-with-error-handling ()
    "Set up zk-lsp with error handling."
    (condition-case err
        (progn
          (when (zk-lsp--server-present-p)
            (lsp-deferred))
          (zk-lsp--setup-buffer))
      (error
       (message "zk-lsp setup failed: %s" (error-message-string err)))))
  
  ;; Safe command wrappers
  (defun my/zk-safe-command (command-fn &rest args)
    "Safely execute zk command with error handling."
    (condition-case err
        (apply command-fn args)
      (error
       (message "zk command failed: %s" (error-message-string err)))))
  
  ;; Wrapped commands
  (defun my/zk-index-safe (&optional force verbose)
    "Safely index notebook."
    (interactive "P")
    (my/zk-safe-command #'zk-index force verbose))
  
  (defun my/zk-new-safe (title &optional content)
    "Safely create new note."
    (interactive "sNote title: ")
    (my/zk-safe-command #'zk-new title content))
  
  ;; Override default commands with safe versions
  (defalias 'zk-index #'my/zk-index-safe)
  (defalias 'zk-new #'my/zk-new-safe))

;;;; Installation Instructions

;; To use any of these configurations:
;;
;; 1. Download zk-lsp.el and place it in your Emacs load path
;; 2. Install dependencies: lsp-mode (and optionally hydra, consult, which-key)
;; 3. Install the zk command-line tool
;; 4. Add one of the above configurations to your init.el
;; 5. Restart Emacs or evaluate the configuration
;; 6. Open a markdown file in a zk notebook to activate

;;;; Troubleshooting

;; If you experience issues:
;;
;; 1. Verify zk is installed: (executable-find "zk")
;; 2. Check LSP server status: M-x lsp-describe-session
;; 3. Enable debugging: (setq lsp-log-io t)
;; 4. Check notebook detection: (zk-lsp--notebook-root)
;; 5. Review server logs if using --log option

(provide 'zk-lsp-config-example)

;;; zk-lsp-config-example.el ends here