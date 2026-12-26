;;; receipt-calc-test.el --- Tests for receipt-calc -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Jimmy

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; Commentary:

;; ERT tests for receipt-calc.  Run with:
;;   emacs -batch -L . -l receipt-calc-test.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'ert)
(require 'receipt-calc)

(ert-deftest receipt-calc-test-basic-total ()
  ;; 10.00 + 2.50, discount 1.00, tax 8.25% on 11.50 = 0.95 (half-up).
  (let ((result (receipt-calc-compute '(1000 250) 825 100 2000)))
    (should (= (plist-get result :subtotal) 1250))
    (should (= (plist-get result :taxable) 1150))
    (should (= (plist-get result :tax) 95))
    (should (= (plist-get result :total) 1245))
    (should (= (plist-get result :change) 755))
    (should (= (plist-get result :balance) 0))))

(ert-deftest receipt-calc-test-half-up-rounding ()
  ;; 0.05% of 10.00 is exactly half a cent: rounds up to 1.
  (should (= (plist-get (receipt-calc-compute '(1000) 5 0 0) :tax) 1))
  ;; Just below half a cent rounds down.
  (should (= (plist-get (receipt-calc-compute '(999) 5 0 0) :tax) 0)))

(ert-deftest receipt-calc-test-tax-after-discount ()
  ;; Tax applies to the discounted amount, not the subtotal.
  (let ((result (receipt-calc-compute '(10000) 1000 5000 0)))
    (should (= (plist-get result :tax) 500))
    (should (= (plist-get result :total) 5500))))

(ert-deftest receipt-calc-test-partial-payment ()
  (let ((result (receipt-calc-compute '(5000) 0 0 2000)))
    (should (= (plist-get result :balance) 3000))
    (should (= (plist-get result :change) 0))))

(ert-deftest receipt-calc-test-exact-payment ()
  (let ((result (receipt-calc-compute '(1234) 0 0 1234)))
    (should (= (plist-get result :change) 0))
    (should (= (plist-get result :balance) 0))))

(ert-deftest receipt-calc-test-discount-exceeds-subtotal ()
  (should-error (receipt-calc-compute '(100) 0 101 0) :type 'user-error))

(ert-deftest receipt-calc-test-negative-inputs ()
  (should-error (receipt-calc-compute '(-1) 0 0 0) :type 'user-error)
  (should-error (receipt-calc-compute '(100) -5 0 0) :type 'user-error))

(ert-deftest receipt-calc-test-parse-cents ()
  (should (= (receipt-calc-parse-cents "12") 1200))
  (should (= (receipt-calc-parse-cents "12.5") 1250))
  (should (= (receipt-calc-parse-cents "12.45") 1245))
  (should (= (receipt-calc-parse-cents "0.07") 7))
  (should-error (receipt-calc-parse-cents "12.345") :type 'user-error)
  (should-error (receipt-calc-parse-cents "abc") :type 'user-error)
  (should-error (receipt-calc-parse-cents "-1.00") :type 'user-error))

(ert-deftest receipt-calc-test-parse-rate ()
  (should (= (receipt-calc-parse-rate-bp "8.25") 825))
  (should (= (receipt-calc-parse-rate-bp "0") 0)))

(ert-deftest receipt-calc-test-format-money ()
  (should (equal (receipt-calc-format-money 1245) "12.45"))
  (should (equal (receipt-calc-format-money 7) "0.07"))
  (should (equal (receipt-calc-format-money -100) "-1.00")))

(ert-deftest receipt-calc-test-format-summary ()
  (let ((summary (receipt-calc-format-summary
                  (receipt-calc-compute '(1000 250) 825 100 2000) 825)))
    (should (string-match-p "Subtotal: 12\\.50" summary))
    (should (string-match-p "Discount: -1\\.00" summary))
    (should (string-match-p "Tax (8\\.25%): 0\\.95" summary))
    (should (string-match-p "Total: 12\\.45" summary))
    (should (string-match-p "Change: 7\\.55" summary))))

(ert-deftest receipt-calc-test-insert ()
  (with-temp-buffer
    (receipt-calc-insert "10.00 2.50" "8.25" "1.00" "20.00")
    (should (string-match-p "Total: 12\\.45" (buffer-string)))))

(provide 'receipt-calc-test)
;;; receipt-calc-test.el ends here
