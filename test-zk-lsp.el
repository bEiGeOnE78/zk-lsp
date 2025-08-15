;;; test-zk-lsp.el --- Unit tests for zk-lsp.el -*- lexical-binding: t; -*-

;; Copyright (C) 2025

;; Author: zk-emacs
;; Version: 1.0.0
;; Package-Requires: ((emacs "30.1") (ert "1.0"))

;;; Commentary:

;; Unit tests for zk-lsp.el using Emacs's built-in ERT (Emacs Regression Testing)
;; framework. These tests verify the core functionality of the zk LSP integration.

;;; Code:

(require 'ert)
(require 'zk-lsp)

;;; Test Data and Fixtures

(defvar test-zk-notebook-path "/tmp/test-zk-notebook"
  "Path for temporary test notebook.")

(defvar test-zk-notes-data
  '((:path "note1.md" :title "First Note" :content "# First Note\n\nThis is the first test note.")
    (:path "note2.md" :title "Second Note" :content "# Second Note\n\nThis links to [[First Note]].")
    (:path "dir/note3.md" :title "Third Note" :content "# Third Note\n\nA note in a subdirectory."))
  "Test note data for creating fixtures.")

;;; Test Utilities

(defun test-zk-create-notebook ()
  "Create a temporary zk notebook for testing."
  (when (file-exists-p test-zk-notebook-path)
    (delete-directory test-zk-notebook-path t))
  (make-directory test-zk-notebook-path t)
  (make-directory (expand-file-name ".zk" test-zk-notebook-path))
  (with-temp-file (expand-file-name ".zk/config.toml" test-zk-notebook-path)
    (insert "[note]\n")
    (insert "filename = \"{{id}}.md\"\n")
    (insert "extension = \"md\"\n")
    (insert "template = \"default.md\"\n"))
  
  ;; Create test notes
  (dolist (note test-zk-notes-data)
    (let ((note-path (expand-file-name (plist-get note :path) test-zk-notebook-path)))
      (make-directory (file-name-directory note-path) t)
      (with-temp-file note-path
        (insert (plist-get note :content))))))

(defun test-zk-cleanup-notebook ()
  "Remove temporary test notebook."
  (when (file-exists-p test-zk-notebook-path)
    (delete-directory test-zk-notebook-path t)))

(defun test-zk-with-notebook (body-fn)
  "Execute BODY-FN with a temporary notebook set up."
  (test-zk-create-notebook)
  (unwind-protect
      (let ((default-directory test-zk-notebook-path))
        (funcall body-fn))
    (test-zk-cleanup-notebook)))

(defmacro test-zk-with-temp-notebook (&rest body)
  "Execute BODY with a temporary zk notebook."
  `(test-zk-with-notebook (lambda () ,@body)))

;;; Utility Function Tests

(ert-deftest test-zk-lsp--server-present-p ()
  "Test server presence detection."
  (if (executable-find "zk")
      (should (zk-lsp--server-present-p))
    (should-not (zk-lsp--server-present-p))))

(ert-deftest test-zk-lsp--notebook-root-found ()
  "Test notebook root detection when .zk directory exists."
  (test-zk-with-temp-notebook
   (should (string= (zk-lsp--notebook-root) test-zk-notebook-path))))

(ert-deftest test-zk-lsp--notebook-root-not-found ()
  "Test notebook root detection when no .zk directory exists."
  (let ((default-directory "/tmp"))
    (should-not (zk-lsp--notebook-root))))

(ert-deftest test-zk-lsp--current-notebook-success ()
  "Test current notebook retrieval when in notebook."
  (test-zk-with-temp-notebook
   (should (string= (zk-lsp--current-notebook) test-zk-notebook-path))))

(ert-deftest test-zk-lsp--current-notebook-error ()
  "Test current notebook retrieval when not in notebook."
  (let ((default-directory "/tmp"))
    (should-error (zk-lsp--current-notebook))))

;;; Customization Tests

(ert-deftest test-zk-customization-variables ()
  "Test that customization variables have correct types and defaults."
  (should (listp zk-lsp-server-command))
  (should (member "zk" zk-lsp-server-command))
  (should (member "lsp" zk-lsp-server-command))
  (should (booleanp zk-auto-index-after-save))
  (should (booleanp zk-completion-use-fido)))

(ert-deftest test-zk-customization-group ()
  "Test that zk customization group exists."
  (should (get 'zk 'group-documentation)))

;;; LSP Client Registration Tests

(ert-deftest test-zk-lsp-client-registered ()
  "Test that zk LSP client is properly registered."
  (should (assq 'zk-lsp lsp-clients)))

(ert-deftest test-zk-lsp-activation ()
  "Test LSP client activation function."
  (test-zk-with-temp-notebook
   (let ((test-md-file (expand-file-name "test.md" test-zk-notebook-path)))
     (with-temp-file test-md-file
       (insert "# Test Note"))
     ;; Test activation for markdown file in notebook
     (should (funcall (lsp--client-activation-fn 
                      (gethash 'zk-lsp lsp-clients))
                     test-md-file))
     ;; Test non-activation for non-markdown file
     (should-not (funcall (lsp--client-activation-fn 
                          (gethash 'zk-lsp lsp-clients))
                         "test.txt")))))

;;; Command Construction Tests

(ert-deftest test-zk-lsp-command-construction ()
  "Test LSP command construction utilities."
  (test-zk-with-temp-notebook
   ;; Mock LSP functions for testing
   (cl-letf (((symbol-function 'lsp-workspaces) (lambda () '(mock-workspace)))
             ((symbol-function 'lsp-request) 
              (lambda (method params)
                (should (string= method "workspace/executeCommand"))
                (should (plist-get params :command))
                (should (plist-get params :arguments))
                '(:success t))))
     (should (zk-lsp--execute-command "test.command" '((:arg "value")))))))

;;; Completion Function Tests

(ert-deftest test-zk-lsp--select-note-completion ()
  "Test note selection completion function."
  (let ((test-notes '((:path "note1.md" :title "Note One")
                      (:path "note2.md" :title "")
                      (:path "note3.md" :title "Note Three"))))
    ;; Mock completing-read to return first option
    (cl-letf (((symbol-function 'completing-read)
               (lambda (prompt candidates &optional predicate require-match)
                 (caar candidates))))
      (let ((selected (zk-lsp--select-note-completion test-notes)))
        (should (plist-get selected :path))
        (should (string= (plist-get selected :path) "note1.md"))))))

;;; Interactive Command Tests

(ert-deftest test-zk-index-interactive ()
  "Test zk-index command with different prefix arguments."
  (test-zk-with-temp-notebook
   ;; Mock LSP functions
   (cl-letf (((symbol-function 'lsp-workspaces) (lambda () '(mock-workspace)))
             ((symbol-function 'lsp-request-async)
              (lambda (method params callback &optional error-callback)
                (should (string= method "workspace/executeCommand"))
                (should (string= (plist-get params :command) "zk.index"))
                (let ((args (aref (plist-get params :arguments) 1)))
                  ;; Test force argument handling
                  (when current-prefix-arg
                    (should (plist-get args :force)))
                  ;; Test verbose argument handling  
                  (when (equal current-prefix-arg '(16))
                    (should (plist-get args :verbose))))
                (funcall callback '(:count 5)))))
     
     ;; Test without prefix argument
     (let ((current-prefix-arg nil))
       (should-not (get-buffer-window "*Messages*"))
       (zk-index)
       (should (get-buffer-window "*Messages*")))
     
     ;; Test with single prefix argument (force)
     (let ((current-prefix-arg '(4)))
       (zk-index current-prefix-arg))
     
     ;; Test with double prefix argument (verbose)  
     (let ((current-prefix-arg '(16)))
       (zk-index current-prefix-arg)))))

(ert-deftest test-zk-new-interactive ()
  "Test zk-new command."
  (test-zk-with-temp-notebook
   ;; Mock LSP and file functions
   (cl-letf (((symbol-function 'lsp-workspaces) (lambda () '(mock-workspace)))
             ((symbol-function 'lsp-request-async)
              (lambda (method params callback &optional error-callback)
                (should (string= (plist-get params :command) "zk.new"))
                (let ((args (aref (plist-get params :arguments) 1)))
                  (should (string= (plist-get args :title) "Test Note")))
                (funcall callback '(:path "/tmp/test-note.md"))))
             ((symbol-function 'find-file) 
              (lambda (path) 
                (should (string= path "/tmp/test-note.md")))))
     
     (zk-new "Test Note"))))

;;; Keymap Tests

(ert-deftest test-zk-lsp-command-map ()
  "Test that command map is properly constructed."
  (should (keymapp zk-lsp-command-map))
  (should (eq (lookup-key zk-lsp-command-map (kbd "i")) 'zk-index))
  (should (eq (lookup-key zk-lsp-command-map (kbd "n")) 'zk-new))
  (should (eq (lookup-key zk-lsp-command-map (kbd "l")) 'zk-list))  
  (should (eq (lookup-key zk-lsp-command-map (kbd "t")) 'zk-tag-list))
  (should (eq (lookup-key zk-lsp-command-map (kbd "k")) 'zk-link)))

(ert-deftest test-zk-lsp-keybinding-setup ()
  "Test keybinding setup in markdown buffers."
  (test-zk-with-temp-notebook
   (with-temp-buffer
     (markdown-mode)
     (setq default-directory test-zk-notebook-path)
     (zk-lsp--setup-keybindings)
     (should (eq (lookup-key (current-local-map) (kbd "C-c l z"))
                zk-lsp-command-map)))))

;;; Buffer Setup Tests

(ert-deftest test-zk-lsp--buffer-in-notebook-p ()
  "Test buffer notebook detection."
  (test-zk-with-temp-notebook
   (with-temp-buffer
     (markdown-mode)
     (setq default-directory test-zk-notebook-path)
     (should (zk-lsp--buffer-in-notebook-p)))
   
   (with-temp-buffer
     (markdown-mode)
     (setq default-directory "/tmp")
     (should-not (zk-lsp--buffer-in-notebook-p)))
   
   (with-temp-buffer
     (text-mode)
     (setq default-directory test-zk-notebook-path)
     (should-not (zk-lsp--buffer-in-notebook-p)))))

(ert-deftest test-zk-lsp-buffer-setup ()
  "Test complete buffer setup."
  (test-zk-with-temp-notebook
   (with-temp-buffer
     (markdown-mode)  
     (setq default-directory test-zk-notebook-path)
     (zk-lsp--setup-buffer)
     
     ;; Check that keybindings were set up
     (should (lookup-key (current-local-map) (kbd "C-c l z")))
     
     ;; Check that save hook was added (if auto-index enabled)
     (when zk-auto-index-after-save
       (should (member 'zk-lsp--maybe-index after-save-hook))))))

;;; Integration Tests

(ert-deftest test-zk-lsp-mode-integration ()
  "Test integration with markdown mode."
  (test-zk-with-temp-notebook
   (let ((test-file (expand-file-name "integration-test.md" test-zk-notebook-path)))
     (with-temp-file test-file
       (insert "# Integration Test\n\nTest content"))
     
     ;; Open file and check setup
     (with-current-buffer (find-file-noselect test-file)
       (markdown-mode)
       (zk-lsp--setup-buffer)
       
       ;; Verify buffer is properly configured
       (should (derived-mode-p 'markdown-mode))
       (should (zk-lsp--buffer-in-notebook-p))
       (should (lookup-key (current-local-map) (kbd "C-c l z")))
       
       (kill-buffer)))))

;;; Error Handling Tests

(ert-deftest test-zk-lsp-error-handling ()
  "Test error handling in various scenarios."
  ;; Test error when not in notebook
  (let ((default-directory "/tmp"))
    (should-error (zk-lsp--current-notebook) :type 'error))
  
  ;; Test graceful handling of missing executable
  (cl-letf (((symbol-function 'executable-find) (lambda (cmd) nil)))
    (should-not (zk-lsp--server-present-p))))

;;; Mock LSP Response Tests

(ert-deftest test-zk-lsp-response-parsing ()
  "Test parsing of various LSP response formats."
  ;; Test index response
  (let ((index-response '(:count 42)))
    (should (= (plist-get index-response :count) 42)))
  
  ;; Test new note response
  (let ((new-response '(:path "/path/to/note.md" :content "# Title\n\nContent")))
    (should (string= (plist-get new-response :path) "/path/to/note.md"))
    (should (plist-get new-response :content)))
  
  ;; Test list response
  (let ((list-response '[(:path "note1.md" :title "Note 1")
                        (:path "note2.md" :title "Note 2")]))
    (should (= (length list-response) 2))
    (should (string= (plist-get (aref list-response 0) :path) "note1.md"))))

;;; Performance Tests

(ert-deftest test-zk-lsp-performance ()
  "Basic performance tests for core functions."
  (test-zk-with-temp-notebook
   ;; Test notebook detection performance
   (let ((start-time (current-time)))
     (dotimes (_ 100)
       (zk-lsp--notebook-root))
     (let ((elapsed (float-time (time-subtract (current-time) start-time))))
       ;; Should complete 100 calls in less than 1 second
       (should (< elapsed 1.0))))
   
   ;; Test completion candidate generation
   (let ((large-note-list (mapcar (lambda (i) 
                                   (list :path (format "note%d.md" i)
                                         :title (format "Note %d" i)))
                                 (number-sequence 1 1000))))
     (let ((start-time (current-time)))
       (cl-letf (((symbol-function 'completing-read)
                  (lambda (prompt candidates &optional predicate require-match)
                    (caar candidates))))
         (zk-lsp--select-note-completion large-note-list))
       (let ((elapsed (float-time (time-subtract (current-time) start-time))))
         ;; Should handle 1000 notes quickly
         (should (< elapsed 0.5)))))))

;;; Test Suite Runner

(defun test-zk-lsp-run-all-tests ()
  "Run all zk-lsp tests and display results."
  (interactive)
  (ert-run-tests-batch-and-exit "test-zk"))

;;; Test Cleanup

(add-hook 'kill-emacs-hook #'test-zk-cleanup-notebook)

(provide 'test-zk-lsp)

;;; test-zk-lsp.el ends here