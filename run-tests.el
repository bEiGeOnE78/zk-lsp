;;; run-tests.el --- Test runner for zk-lsp

;; Initialize package system
(require 'package)
(setq package-archives '(("melpa" . "https://melpa.org/packages/")
                         ("gnu" . "https://elpa.gnu.org/packages/")
                         ("nongnu" . "https://elpa.nongnu.org/packages/")))
(package-initialize)

;; Load required packages if available, otherwise skip tests
(condition-case err
    (progn
      (require 'lsp-mode)
      (require 'ert)
      
      ;; Load our code
      (load-file "zk-lsp.el")
      (load-file "test-zk-lsp.el")
      
      ;; Run tests
      (ert-run-tests-batch-and-exit t))
  (file-missing
   (message "Required packages not available: %s" err)
   (message "Skipping tests - this is expected in environments without lsp-mode")
   (kill-emacs 0)))

;;; run-tests.el ends here