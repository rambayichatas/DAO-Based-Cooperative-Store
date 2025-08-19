(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-already-member (err u102))
(define-constant err-proposal-not-found (err u103))
(define-constant err-already-voted (err u104))
(define-constant err-proposal-ended (err u105))
(define-constant err-insufficient-votes (err u106))
(define-constant err-product-not-found (err u107))

(define-data-var next-proposal-id uint u0)
(define-data-var next-product-id uint u0)
(define-data-var membership-fee uint u1000000)

(define-map members principal bool)
(define-map member-votes { proposal-id: uint, member: principal } bool)

(define-map proposals
  uint
  {
    proposer: principal,
    title: (string-utf8 100),
    description: (string-utf8 500),
    product-id: uint,
    new-price: uint,
    new-supplier: (string-utf8 100),
    votes-for: uint,
    votes-against: uint,
    end-block: uint,
    executed: bool
  }
)

(define-map products
  uint
  {
    name: (string-utf8 100),
    price: uint,
    supplier: (string-utf8 100),
    stock: uint,
    active: bool
  }
)

(define-public (join-cooperative)
  (let ((caller tx-sender))
    (asserts! (not (default-to false (map-get? members caller))) err-already-member)
    (try! (stx-transfer? (var-get membership-fee) caller (as-contract tx-sender)))
    (map-set members caller true)
    (ok true)
  )
)

(define-public (create-proposal (title (string-utf8 100)) (description (string-utf8 500)) (product-id uint) (new-price uint) (new-supplier (string-utf8 100)))
  (let (
    (caller tx-sender)
    (proposal-id (var-get next-proposal-id))
    (end-block (+ stacks-block-height u144))
  )
    (asserts! (default-to false (map-get? members caller)) err-not-member)
    (map-set proposals proposal-id {
      proposer: caller,
      title: title,
      description: description,
      product-id: product-id,
      new-price: new-price,
      new-supplier: new-supplier,
      votes-for: u0,
      votes-against: u0,
      end-block: end-block,
      executed: false
    })
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let (
    (caller tx-sender)
    (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
  )
    (asserts! (default-to false (map-get? members caller)) err-not-member)
    (asserts! (< stacks-block-height (get end-block proposal)) err-proposal-ended)
    (asserts! (is-none (map-get? member-votes { proposal-id: proposal-id, member: caller })) err-already-voted)
    
    (map-set member-votes { proposal-id: proposal-id, member: caller } true)
    
    (if vote-for
      (map-set proposals proposal-id (merge proposal { votes-for: (+ (get votes-for proposal) u1) }))
      (map-set proposals proposal-id (merge proposal { votes-against: (+ (get votes-against proposal) u1) }))
    )
    (ok true)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
    (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
  )
    (asserts! (>= stacks-block-height (get end-block proposal)) err-proposal-ended)
    (asserts! (not (get executed proposal)) err-proposal-ended)
    (asserts! (>= total-votes u3) err-insufficient-votes)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) err-insufficient-votes)
    
    (if (> (get product-id proposal) u0)
      (begin
        (map-set products (get product-id proposal) {
          name: (default-to u"" (get name (map-get? products (get product-id proposal)))),
          price: (get new-price proposal),
          supplier: (get new-supplier proposal),
          stock: (default-to u0 (get stock (map-get? products (get product-id proposal)))),
          active: true
        })
        (map-set proposals proposal-id (merge proposal { executed: true }))
        (ok true)
      )
      (begin
        (let ((product-id (var-get next-product-id)))
          (map-set products product-id {
            name: (get title proposal),
            price: (get new-price proposal),
            supplier: (get new-supplier proposal),
            stock: u0,
            active: true
          })
          (var-set next-product-id (+ product-id u1))
          (map-set proposals proposal-id (merge proposal { executed: true }))
          (ok true)
        )
      )
    )
  )
)

(define-public (update-stock (product-id uint) (new-stock uint))
  (let ((product (unwrap! (map-get? products product-id) err-product-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set products product-id (merge product { stock: new-stock }))
    (ok true)
  )
)

(define-public (purchase-product (product-id uint) (quantity uint))
  (let (
    (product (unwrap! (map-get? products product-id) err-product-not-found))
    (total-cost (* (get price product) quantity))
    (caller tx-sender)
  )
    (asserts! (default-to false (map-get? members caller)) err-not-member)
    (asserts! (get active product) err-product-not-found)
    (asserts! (>= (get stock product) quantity) err-insufficient-votes)
    
    (try! (stx-transfer? total-cost caller (as-contract tx-sender)))
    (map-set products product-id (merge product { stock: (- (get stock product) quantity) }))
    (ok total-cost)
  )
)

(define-read-only (get-member (member principal))
  (default-to false (map-get? members member))
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-product (product-id uint))
  (map-get? products product-id)
)

(define-read-only (get-membership-fee)
  (var-get membership-fee)
)

(define-read-only (has-voted (proposal-id uint) (member principal))
  (is-some (map-get? member-votes { proposal-id: proposal-id, member: member }))
)

(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)
