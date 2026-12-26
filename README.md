# receipt-calc

Receipt totals for Emacs, computed in integer cents — no floating-point
surprises, tax after discount, half-up rounding, partial payments.

## Usage

```
M-x receipt-calc-insert
```

prompts for item amounts (space separated, e.g. `10.00 2.50`), a tax rate in
percent (e.g. `8.25`), a discount and the amount paid, then inserts:

```
Subtotal: 12.50
Discount: -1.00
Tax (8.25%): 0.95
Total: 12.45
Paid: 20.00
Change: 7.55
```

Programmatically:

```elisp
(receipt-calc-compute '(1000 250) 825 100 2000)
;; => (:subtotal 1250 :discount 100 :taxable 1150 :tax 95
;;     :total 1245 :paid 2000 :change 755 :balance 0)
```

Amounts are integer cents; the tax rate is in basis points (825 = 8.25%).
Tax is charged on the amount after discount and rounded half-up to the
nearest cent. Exactly one of `:change` and `:balance` is nonzero unless the
payment is exact, so partial payments report the balance still due.

## Installation

Once accepted into MELPA: `M-x package-install RET receipt-calc RET`.
Until then, clone this repository and add it to your `load-path`.

## About

Maintained by Jimmy, who also builds
[BuildReceipt](https://buildreceipt.com/blank-receipt-template) — a free
receipt generator and blank receipt template that runs entirely in your
browser, with no sign-up and no watermark. The same integer-cents,
tax-after-discount arithmetic powers both.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
