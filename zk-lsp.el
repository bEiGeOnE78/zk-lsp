;;; zk-lsp.el --- Emacs integration for zk via Language Server Protocol -*- lexical-binding: t; -*-

;; Copyright (C) 2025

;; Author: zk-emacs
;; Version: 1.0.0
;; Package-Requires: ((emacs "30.1") (lsp-mode "8.0.0"))
;; Keywords: zettelkasten, notes, markdown, lsp
;; URL: https://github.com/zk-org/zk

;; This file is not part of GNU Emacs.

;;; Commentary:

;; This package provides Emacs integration for zk (https://github.com/zk-org/zk)
;; via the Language Server Protocol. It enables seamless zettelkasten workflows
;; within Emacs using zk's built-in LSP server.
;;
;; Features:
;; - Complete LSP integration (completion, hover, navigation, diagnostics)
;; - All zk commands accessible via C-c l z prefix
;; - Async operations for large notebooks
;; - Built-in completion integration
;; - Notebook auto-discovery
;; - Error handling and user feedback

;;; Code:

(require 'lsp-mode)
(require 'project)

(defgroup zk nil
  "Integration with zk zettelkasten via LSP."
  :group 'tools
  :prefix "zk-")

(defcustom zk-lsp-server-command '("zk" "lsp")
  "Command to start the zk LSP server."
  :type '(repeat string)
  :group 'zk)

(defcustom zk-auto-index-after-save t
  "Whether to automatically index the notebook after saving notes."
  :type 'boolean
  :group 'zk)

(defcustom zk-completion-use-fido t
  "Whether to use fido-mode for zk completion when available."
  :type 'boolean
  :group 'zk)

;;; LSP Client Registration

(defun zk-lsp--notebook-root ()
  "Find the notebook root directory by looking for .zk directory."
  (when-let ((project-root (or (project-current)
                               (locate-dominating-file default-directory ".zk"))))
    (if (project-current)
        (project-root project-root)
      project-root)))

(defun zk-lsp--server-present-p ()
  "Check if zk command is available in PATH."
  (executable-find "zk"))

(lsp-register-client
 (make-lsp-client
  :new-connection (lsp-stdio-connection
                   (lambda () zk-lsp-server-command)
                   (lambda () (zk-lsp--server-present-p)))
  :activation-fn (lambda (filename &optional _)
                   (and (or (derived-mode-p 'markdown-mode)
                           (derived-mode-p 'gfm-mode)
                           (string-match-p "\\.md\\'" filename))
                        (zk-lsp--notebook-root)))
  :server-id 'zk-lsp
  :priority 1))

;;; Core Interactive Functions

(defun zk-lsp--ensure-server ()
  "Ensure LSP server is running for current buffer."
  (unless (lsp-workspaces)
    (lsp-deferred)))

(defun zk-lsp--current-notebook ()
  "Get the current notebook path."
  (or (zk-lsp--notebook-root)
      (error "Not in a zk notebook (no .zk directory found)")))

(defun zk-lsp--execute-command (command &optional args)
  "Execute a zk LSP command with ARGS."
  (zk-lsp--ensure-server)
  (let ((notebook-path (zk-lsp--current-notebook)))
    (lsp-request "workspace/executeCommand"
                 `(:command ,command
                   :arguments ,(vconcat (list notebook-path) args)))))

(defun zk-lsp--execute-command-async (command callback &optional args)
  "Execute a zk LSP command asynchronously with CALLBACK."
  (zk-lsp--ensure-server)
  (let ((notebook-path (zk-lsp--current-notebook)))
    (lsp-request-async "workspace/executeCommand"
                       `(:command ,command
                         :arguments ,(vconcat (list notebook-path) args))
                       callback)))

;;;###autoload
(defun zk-index (&optional force verbose)
  "Index the current notebook.
With prefix arg FORCE, force reindexing even if up-to-date.
With double prefix arg, enable VERBOSE output."
  (interactive "P")
  (let ((force-val (if force t nil))
        (verbose-val (if (equal force '(16)) t nil)))
    (zk-lsp--execute-command-async
     "zk.index"
     (lambda (result)
       (message "Notebook indexed: %s notes processed"
                (or (plist-get result :count) "unknown")))
     (list (list :force force-val :verbose verbose-val)))))

;;;###autoload
(defun zk-new (title &optional content template group)
  "Create a new note with TITLE.
Optionally specify CONTENT, TEMPLATE, and GROUP."
  (interactive "sNote title: ")
  (let ((args (list :title title)))
    (when content (plist-put args :content content))
    (when template (plist-put args :template template))
    (when group (plist-put args :group group))
    (plist-put args :edit t)
    
    (zk-lsp--execute-command-async
     "zk.new"
     (lambda (result)
       (let ((path (plist-get result :path)))
         (when path
           (find-file path)
           (message "Created note: %s" (file-name-nondirectory path)))))
     (list args))))

(defun zk-lsp--select-note-completion (notes)
  "Use completion to select from NOTES."
  (let* ((candidates (mapcar (lambda (note)
                              (let ((title (plist-get note :title))
                                    (path (plist-get note :path)))
                                (cons (if (string-empty-p title)
                                          path
                                        (format "%s (%s)" title path))
                                      note)))
                            notes))
         (choice (completing-read "Select note: " candidates nil t)))
    (cdr (assoc choice candidates))))

;;;###autoload
(defun zk-list (&optional match)
  "List notes in the current notebook.
With MATCH, filter notes containing the given text."
  (interactive "sMatch (optional): ")
  (let ((args (list :select ["path" "title" "lead" "tags"])))
    (unless (string-empty-p match)
      (plist-put args :match (vector match)))
    
    (zk-lsp--execute-command-async
     "zk.list"
     (lambda (result)
       (if result
           (let ((note (zk-lsp--select-note-completion result)))
             (when note
               (find-file (expand-file-name 
                          (plist-get note :path)
                          (zk-lsp--current-notebook)))))
         (message "No notes found")))
     (list args))))

;;;###autoload
(defun zk-tag-list ()
  "List all tags in the current notebook."
  (interactive)
  (zk-lsp--execute-command-async
   "zk.tag.list"
   (lambda (result)
     (if result
         (let* ((tags (mapcar (lambda (tag)
                               (format "%s (%d notes)"
                                       (plist-get tag :name)
                                       (plist-get tag :noteCount)))
                             result))
                (choice (completing-read "Tag: " tags nil t)))
           (message "Selected: %s" choice))
       (message "No tags found")))
   nil))

;;;###autoload
(defun zk-link ()
  "Insert a link to another note at point."
  (interactive)
  (let ((args (list :select ["path" "title"])))
    (zk-lsp--execute-command-async
     "zk.list"
     (lambda (result)
       (if result
           (let ((note (zk-lsp--select-note-completion result)))
             (when note
               (let ((path (plist-get note :path))
                     (title (plist-get note :title)))
                 (zk-lsp--execute-command-async
                  "zk.link"
                  (lambda (result)
                    (message "Inserted link to: %s" 
                             (file-name-nondirectory 
                              (plist-get result :path))))
                  (list (list :path path
                             :location (list :uri (lsp--buffer-uri)
                                           :range (lsp--region-to-range 
                                                  (point) (point)))
                             :title title))))))
         (message "No notes found")))
     (list args))))

;;; Keybinding Setup

(defvar zk-lsp-command-map
  (let ((map (make-sparse-keymap)))
    (define-key map (kbd "i") #'zk-index)
    (define-key map (kbd "n") #'zk-new)
    (define-key map (kbd "l") #'zk-list)
    (define-key map (kbd "t") #'zk-tag-list)
    (define-key map (kbd "k") #'zk-link)
    map)
  "Keymap for zk LSP commands.")

(defun zk-lsp--setup-keybindings ()
  "Set up keybindings for zk LSP commands."
  (when (derived-mode-p 'markdown-mode 'gfm-mode)
    (local-set-key (kbd "C-c l z") zk-lsp-command-map)))

;;; Mode Integration

(defun zk-lsp--buffer-in-notebook-p ()
  "Check if current buffer is in a zk notebook."
  (and (or (derived-mode-p 'markdown-mode)
           (derived-mode-p 'gfm-mode))
       (zk-lsp--notebook-root)))

(defun zk-lsp--setup-buffer ()
  "Set up current buffer for zk LSP integration."
  (when (zk-lsp--buffer-in-notebook-p)
    (zk-lsp--setup-keybindings)
    (when zk-auto-index-after-save
      (add-hook 'after-save-hook #'zk-lsp--maybe-index nil t))))

(defun zk-lsp--maybe-index ()
  "Index notebook after saving if in a notebook."
  (when (zk-lsp--buffer-in-notebook-p)
    (zk-index)))

;;; Use-package Configuration

;;;###autoload
(eval-after-load 'lsp-mode
  '(progn
     (add-hook 'markdown-mode-hook #'zk-lsp--setup-buffer)
     (add-hook 'gfm-mode-hook #'zk-lsp--setup-buffer)))

(provide 'zk-lsp)

;;; zk-lsp.el ends here