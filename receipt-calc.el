;;; receipt-calc.el --- Receipt totals in integer cents -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Jimmy

;; Author: Jimmy <contact@aippt.org>
;; Version: 1.0.0
;; Package-Requires: ((emacs "26.1"))
;; URL: https://buildreceipt.com/blank-receipt-template
;; Keywords: convenience, finance

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.
;;
;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.
;;
;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; Compute receipt totals without floating-point surprises and insert a
;; plain-text receipt summary at point.
;;
;; All money is handled in integer cents.  Tax is charged on the amount
;; after discount and rounded half-up to the nearest cent, matching how
;; most point-of-sale systems print totals.  Partial payment is
;; supported: the result reports both change due and balance remaining.
;;
;; Usage:
;;
;;   M-x receipt-calc-insert
;;
;; prompts for item amounts (space separated, e.g. "10.00 2.50"), a tax
;; rate in percent (e.g. "8.25"), a discount and the amount paid, then
;; inserts a summary like:
;;
;;   Subtotal: 12.50
;;   Discount: -1.00
;;   Tax (8.25%): 0.95
;;   Total: 12.45
;;   Paid: 20.00
;;   Change: 7.55
;;
;; Programmatically, `receipt-calc-compute' takes item amounts in
;; cents, a tax rate in basis points (825 = 8.25%), a discount in
;; cents and the amount paid in cents, and returns a plist.
;;
;; The same arithmetic powers the free receipt generator and blank
;; receipt template at https://buildreceipt.com/blank-receipt-template
;; (no sign-up, no watermark, runs in the browser).

;;; Code:

(require 'subr-x)

(defun receipt-calc--check-nonnegative (value name)
  "Signal a user error unless VALUE is a nonnegative integer.
NAME identifies the argument in the error message."
  (unless (and (integerp value) (>= value 0))
    (user-error "%s must be a nonnegative integer number of cents, got %S"
                name value))
  value)

;;;###autoload
(defun receipt-calc-compute (items tax-rate-bp discount paid)
  "Compute receipt totals in integer cents.

ITEMS is a list of item amounts in cents.  TAX-RATE-BP is the tax
rate in basis points (825 means 8.25%).  DISCOUNT and PAID are in
cents.  Tax is charged after the discount and rounded half-up.

Return a plist with keys :subtotal, :discount, :taxable, :tax,
:total, :paid, :change and :balance, all in cents.  Exactly one of
:change and :balance is nonzero unless the payment is exact."
  (dolist (item items)
    (receipt-calc--check-nonnegative item "Item amount"))
  (receipt-calc--check-nonnegative tax-rate-bp "Tax rate")
  (receipt-calc--check-nonnegative discount "Discount")
  (receipt-calc--check-nonnegative paid "Amount paid")
  (let* ((subtotal (apply #'+ 0 items))
         (taxable (- subtotal discount)))
    (when (< taxable 0)
      (user-error "Discount %d exceeds subtotal %d" discount subtotal))
    (let* (;; Half-up: add half the divisor before integer division.
           (tax (/ (+ (* taxable tax-rate-bp) 5000) 10000))
           (total (+ taxable tax)))
      (list :subtotal subtotal
            :discount discount
            :taxable taxable
            :tax tax
            :total total
            :paid paid
            :change (max 0 (- paid total))
            :balance (max 0 (- total paid))))))

(defun receipt-calc-format-money (cents)
  "Format integer CENTS as a decimal string, e.g. 1245 -> \"12.45\"."
  (let ((sign (if (< cents 0) "-" ""))
        (absolute (abs cents)))
    (format "%s%d.%02d" sign (/ absolute 100) (% absolute 100))))

(defun receipt-calc-parse-cents (string)
  "Parse a decimal amount STRING such as \"12.5\" into integer cents.
At most two decimal places are accepted; anything else is an error,
so amounts are never silently rounded."
  (unless (string-match "\\`\\([0-9]+\\)\\(?:\\.\\([0-9]\\{1,2\\}\\)\\)?\\'"
                        string)
    (user-error "Invalid amount: %s" string))
  (let ((dollars (string-to-number (match-string 1 string)))
        (fraction (match-string 2 string)))
    (+ (* dollars 100)
       (if fraction
           (* (string-to-number fraction)
              (if (= (length fraction) 1) 10 1))
         0))))

(defun receipt-calc-parse-rate-bp (string)
  "Parse a tax rate percent STRING such as \"8.25\" into basis points."
  ;; A percent with two decimals is exactly basis points in cents form.
  (receipt-calc-parse-cents string))

(defun receipt-calc-format-summary (result tax-rate-bp)
  "Format RESULT plist from `receipt-calc-compute' as receipt text.
TAX-RATE-BP is shown as a percentage on the tax line."
  (let ((lines
         (list (format "Subtotal: %s"
                       (receipt-calc-format-money
                        (plist-get result :subtotal))))))
    (when (> (plist-get result :discount) 0)
      (push (format "Discount: -%s"
                    (receipt-calc-format-money
                     (plist-get result :discount)))
            lines))
    (push (format "Tax (%s%%): %s"
                  (receipt-calc-format-money tax-rate-bp)
                  (receipt-calc-format-money (plist-get result :tax)))
          lines)
    (push (format "Total: %s"
                  (receipt-calc-format-money (plist-get result :total)))
          lines)
    (push (format "Paid: %s"
                  (receipt-calc-format-money (plist-get result :paid)))
          lines)
    (cond
     ((> (plist-get result :change) 0)
      (push (format "Change: %s"
                    (receipt-calc-format-money
                     (plist-get result :change)))
            lines))
     ((> (plist-get result :balance) 0)
      (push (format "Balance due: %s"
                    (receipt-calc-format-money
                     (plist-get result :balance)))
            lines)))
    (concat (mapconcat #'identity (nreverse lines) "\n") "\n")))

;;;###autoload
(defun receipt-calc-insert (items-string tax-string discount-string paid-string)
  "Insert a receipt summary at point.
ITEMS-STRING holds space-separated item amounts, TAX-STRING the tax
rate in percent, DISCOUNT-STRING and PAID-STRING amounts; an empty
discount or paid string means zero."
  (interactive
   (list (read-string "Item amounts (space separated): ")
         (read-string "Tax rate percent (e.g. 8.25): ")
         (read-string "Discount (blank for none): ")
         (read-string "Amount paid (blank for none): ")))
  (let* ((items (mapcar #'receipt-calc-parse-cents
                        (split-string items-string nil t)))
         (tax-rate-bp (if (string-empty-p tax-string)
                          0
                        (receipt-calc-parse-rate-bp tax-string)))
         (discount (if (string-empty-p discount-string)
                       0
                     (receipt-calc-parse-cents discount-string)))
         (paid (if (string-empty-p paid-string)
                   0
                 (receipt-calc-parse-cents paid-string)))
         (result (receipt-calc-compute items tax-rate-bp discount paid)))
    (insert (receipt-calc-format-summary result tax-rate-bp))))

(provide 'receipt-calc)
;;; receipt-calc.el ends here
