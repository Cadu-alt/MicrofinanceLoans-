;; microfinance-loans.clar - Small business lending platform
;; Flexible loan terms with automated payment calculations

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_STATE (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_INVALID_INPUT (err u104))
(define-constant ERR_DUPLICATE_ENTRY (err u105))
(define-constant ERR_AMOUNT_EXCEEDS_LIMIT (err u106))
(define-constant ERR_LOAN_IN_DEFAULT (err u107))
(define-constant ERR_INSUFFICIENT_CREDIT (err u108))

;; Constants
(define-constant LENDER_ROLE {active: u1, inactive: u2})
(define-constant LOAN_STATUS {pending: u1, approved: u2, active: u3, paid-off: u4, defaulted: u5})
(define-constant MAX_LOAN_AMOUNT u1000000000) ;; 1 billion STX max
(define-constant MIN_LOAN_AMOUNT u100000) ;; 100k STX min
(define-constant DEFAULT_GRACE_PERIOD u12960) ;; 90 days in blocks
(define-constant ZERO_ADDRESS 'SP000000000000000000002Q6VF78)

;; Data variables
(define-data-var lending-platform-admin principal tx-sender)
(define-data-var loan-counter uint u0)
(define-data-var payment-counter uint u0)
(define-data-var total-disbursed uint u0)
(define-data-var total-repaid uint u0)
(define-data-var reserve-fund uint u0)

;; Data maps
(define-map lender-profiles principal {
  name: (string-utf8 50),
  total-lent: uint,
  total-recovered: uint,
  status: uint,
  created-at: uint
})

(define-map borrower-profiles principal {
  name: (string-utf8 50),
  credit-score: uint,
  total-borrowed: uint,
  total-repaid: uint,
  active-loans: uint,
  created-at: uint
})

(define-map microfinance-loans uint {
  borrower: principal,
  lender: principal,
  principal-amount: uint,
  interest-rate: uint,
  loan-term: uint,
  monthly-payment: uint,
  status: uint,
  disbursed-at: (optional uint),
  due-date: (optional uint),
  next-payment-due: (optional uint),
  total-paid: uint,
  default-grace-used: bool
})

(define-map loan-payments {loan-id: uint, payment-id: uint} {
  amount-paid: uint,
  payment-date: uint,
  late-fee: uint
})

;; Read-only functions
(define-read-only (get-lender (lender principal))
  (map-get? lender-profiles lender))

(define-read-only (get-borrower (borrower principal))
  (map-get? borrower-profiles borrower))

(define-read-only (get-loan (loan-id uint))
  (map-get? microfinance-loans loan-id))

(define-read-only (get-reserve-fund)
  (var-get reserve-fund))

(define-read-only (get-total-disbursed)
  (var-get total-disbursed))

(define-read-only (calculate-monthly-payment (principal-amount uint) (interest-rate uint) (term-months uint))
  (if (is-eq term-months u0)
    u0
    (/ (* principal-amount (+ u10000 interest-rate)) (* term-months u10000))))

;; Helper functions
(define-private (is-admin)
  (is-eq tx-sender (var-get lending-platform-admin)))

(define-private (is-active-lender)
  (match (get-lender tx-sender)
    lender (is-eq (get status lender) (get active LENDER_ROLE))
    false))

(define-private (validate-string-50 (input (string-utf8 50)))
  (and (> (len input) u0) (<= (len input) u50)))

(define-private (validate-loan-amount (amount uint))
  (and (>= amount MIN_LOAN_AMOUNT) (<= amount MAX_LOAN_AMOUNT)))

(define-private (validate-interest-rate (rate uint))
  (and (> rate u0) (<= rate u3000))) ;; Max 30% annual

(define-private (validate-loan-term (months uint))
  (and (> months u0) (<= months u60))) ;; Max 5 years

;; Public functions
(define-public (register-lender (name (string-utf8 50)))
  (begin
    (asserts! (validate-string-50 name) ERR_INVALID_INPUT)
    (asserts! (is-none (get-lender tx-sender)) ERR_DUPLICATE_ENTRY)
    (map-set lender-profiles tx-sender {
      name: name,
      total-lent: u0,
      total-recovered: u0,
      status: (get active LENDER_ROLE),
      created-at: stacks-block-height
    })
    (ok true)))

(define-public (register-borrower (name (string-utf8 50)) (initial-credit-score uint))
  (begin
    (asserts! (validate-string-50 name) ERR_INVALID_INPUT)
    (asserts! (and (>= initial-credit-score u300) (<= initial-credit-score u850)) ERR_INVALID_INPUT)
    (asserts! (is-none (get-borrower tx-sender)) ERR_DUPLICATE_ENTRY)
    (map-set borrower-profiles tx-sender {
      name: name,
      credit-score: initial-credit-score,
      total-borrowed: u0,
      total-repaid: u0,
      active-loans: u0,
      created-at: stacks-block-height
    })
    (ok true)))

(define-public (request-loan (lender principal) (loan-amount uint) (interest-rate uint) (term-months uint))
  (begin
    (asserts! (validate-loan-amount loan-amount) ERR_INVALID_INPUT)
    (asserts! (validate-interest-rate interest-rate) ERR_INVALID_INPUT)
    (asserts! (validate-loan-term term-months) ERR_INVALID_INPUT)
    (asserts! (is-some (get-lender lender)) ERR_NOT_FOUND)
    (asserts! (is-some (get-borrower tx-sender)) ERR_INSUFFICIENT_CREDIT)
    
    (let ((borrower-data (unwrap! (get-borrower tx-sender) ERR_NOT_FOUND)))
      (asserts! (>= (get credit-score borrower-data) u500) ERR_INSUFFICIENT_CREDIT)
      
      (let ((loan-id (+ (var-get loan-counter) u1))
            (monthly-payment (calculate-monthly-payment loan-amount interest-rate term-months)))
        (var-set loan-counter loan-id)
        (map-set microfinance-loans loan-id {
          borrower: tx-sender,
          lender: lender,
          principal-amount: loan-amount,
          interest-rate: interest-rate,
          loan-term: term-months,
          monthly-payment: monthly-payment,
          status: (get pending LOAN_STATUS),
          disbursed-at: none,
          due-date: none,
          next-payment-due: none,
          total-paid: u0,
          default-grace-used: false
        })
        (ok loan-id)))))

(define-public (approve-loan (loan-id uint))
  (let ((loan (unwrap! (get-loan loan-id) ERR_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get lender loan)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status loan) (get pending LOAN_STATUS)) ERR_INVALID_STATE)
    (asserts! (is-active-lender) ERR_UNAUTHORIZED)
    
    (map-set microfinance-loans loan-id (merge loan {status: (get approved LOAN_STATUS)}))
    (ok true)))

(define-public (disburse-loan (loan-id uint))
  (let ((loan (unwrap! (get-loan loan-id) ERR_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get lender loan)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status loan) (get approved LOAN_STATUS)) ERR_INVALID_STATE)
    
    ;; Transfer principal to borrower
    (try! (stx-transfer? (get principal-amount loan) tx-sender (get borrower loan)))
    
    ;; Update loan
    (let ((due-date (+ stacks-block-height u4320))) ;; 30 days
      (map-set microfinance-loans loan-id (merge loan {
        status: (get active LOAN_STATUS),
        disbursed-at: (some stacks-block-height),
        due-date: (some due-date),
        next-payment-due: (some due-date)
      }))
      
      ;; Update borrower
      (match (get-borrower (get borrower loan))
        borrower (map-set borrower-profiles (get borrower loan) (merge borrower {
          total-borrowed: (+ (get total-borrowed borrower) (get principal-amount loan)),
          active-loans: (+ (get active-loans borrower) u1)
        }))
        false)
      
      ;; Update lender
      (match (get-lender (get lender loan))
        lender (map-set lender-profiles (get lender loan) (merge lender {
          total-lent: (+ (get total-lent lender) (get principal-amount loan))
        }))
        false)
      
      (var-set total-disbursed (+ (var-get total-disbursed) (get principal-amount loan)))
      (ok true))))

(define-public (make-payment (loan-id uint) (payment-amount uint))
  (let ((loan (unwrap! (get-loan loan-id) ERR_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get borrower loan)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status loan) (get active LOAN_STATUS)) ERR_INVALID_STATE)
    (asserts! (> payment-amount u0) ERR_INVALID_INPUT)
    (asserts! (<= (+ (get total-paid loan) payment-amount) (get principal-amount loan)) ERR_AMOUNT_EXCEEDS_LIMIT)
    
    ;; Transfer payment to lender
    (try! (stx-transfer? payment-amount tx-sender (get lender loan)))
    
    ;; Extract next-payment-due directly from loan tuple instead of calling function
    (let ((late-fee (if (> stacks-block-height (unwrap! (get next-payment-due loan) ERR_NOT_FOUND)) u10000 u0))
          (next-due (+ (unwrap! (get next-payment-due loan) ERR_NOT_FOUND) u4320)))
      
      ;; Update loan
      (map-set microfinance-loans loan-id (merge loan {
        total-paid: (+ (get total-paid loan) payment-amount),
        next-payment-due: (some next-due)
      }))
      
      ;; Log payment
      (let ((payment-id (+ (var-get payment-counter) u1)))
        (var-set payment-counter payment-id)
        (map-set loan-payments {loan-id: loan-id, payment-id: payment-id} {
          amount-paid: payment-amount,
          payment-date: stacks-block-height,
          late-fee: late-fee
        })
        
        ;; Fixed return type consistency - ensure both if/else branches return the same response type
        (if (is-eq (+ (get total-paid loan) payment-amount) (get principal-amount loan))
          (begin
            (map-set microfinance-loans loan-id (merge loan {status: (get paid-off LOAN_STATUS)}))
            (match (get-borrower (get borrower loan))
              borrower (map-set borrower-profiles (get borrower loan) (merge borrower {
                total-repaid: (+ (get total-repaid borrower) payment-amount),
                active-loans: (- (get active-loans borrower) u1)
              }))
              false)
            (var-set total-repaid (+ (var-get total-repaid) payment-amount))
            (ok true)
          )
          (ok true))
        ))))

;; Admin functions
(define-public (deactivate-lender (lender principal))
  (begin
    (asserts! (is-admin) ERR_UNAUTHORIZED)
    (let ((lender-data (unwrap! (get-lender lender) ERR_NOT_FOUND)))
      (map-set lender-profiles lender (merge lender-data {status: (get inactive LENDER_ROLE)}))
      (ok true))))

(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-admin) ERR_UNAUTHORIZED)
    (asserts! (not (is-eq new-admin ZERO_ADDRESS)) ERR_INVALID_INPUT)
    (var-set lending-platform-admin new-admin)
    (ok true)))
