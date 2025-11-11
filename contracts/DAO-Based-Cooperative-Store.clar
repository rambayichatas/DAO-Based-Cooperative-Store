(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-already-member (err u102))
(define-constant err-proposal-not-found (err u103))
(define-constant err-already-voted (err u104))
(define-constant err-proposal-ended (err u105))
(define-constant err-insufficient-votes (err u106))
(define-constant err-product-not-found (err u107))

(define-constant reputation-proposal-success u50)
(define-constant reputation-proposal-fail u25)
(define-constant reputation-vote-participation u5)
(define-constant reputation-purchase-activity u10)
(define-constant reputation-tier-bronze u100)
(define-constant reputation-tier-silver u300)
(define-constant reputation-tier-gold u600)
(define-constant err-insufficient-reputation (err u108))

(define-constant err-cannot-delegate-self (err u109))
(define-constant err-invalid-delegation (err u110))
(define-constant delegation-limit u10)

(define-constant err-dividend-not-available (err u111))
(define-constant err-below-minimum-activity (err u112))
(define-constant minimum-activity-score u50)
(define-constant dividend-period-blocks u4320)

(define-data-var last-dividend-block uint u0)
(define-data-var dividend-pool uint u0)
(define-map dividend-claims principal uint)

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


(define-map member-reputation principal uint)
(define-map member-activity 
  principal 
  { 
    proposals-created: uint,
    votes-cast: uint,
    purchases-made: uint,
    last-active-block: uint
  }
)

(define-public (update-reputation-vote (member principal))
  (let ((current-rep (default-to u0 (map-get? member-reputation member)))
        (activity (default-to { proposals-created: u0, votes-cast: u0, purchases-made: u0, last-active-block: u0 } 
                               (map-get? member-activity member))))
    (map-set member-reputation member (+ current-rep reputation-vote-participation))
    (map-set member-activity member 
      (merge activity { 
        votes-cast: (+ (get votes-cast activity) u1),
        last-active-block: stacks-block-height 
      }))
    (ok true)
  )
)

(define-public (update-reputation-proposal (member principal) (success bool))
  (let ((current-rep (default-to u0 (map-get? member-reputation member)))
        (activity (default-to { proposals-created: u0, votes-cast: u0, purchases-made: u0, last-active-block: u0 } 
                               (map-get? member-activity member)))
        (rep-change (if success reputation-proposal-success reputation-proposal-fail)))
    (map-set member-reputation member 
      (if success 
        (+ current-rep rep-change)
        (if (>= current-rep rep-change) (- current-rep rep-change) u0)))
    (map-set member-activity member 
      (merge activity { 
        proposals-created: (+ (get proposals-created activity) u1),
        last-active-block: stacks-block-height 
      }))
    (ok true)
  )
)

(define-public (update-reputation-purchase (member principal))
  (let ((current-rep (default-to u0 (map-get? member-reputation member)))
        (activity (default-to { proposals-created: u0, votes-cast: u0, purchases-made: u0, last-active-block: u0 } 
                               (map-get? member-activity member))))
    (map-set member-reputation member (+ current-rep reputation-purchase-activity))
    (map-set member-activity member 
      (merge activity { 
        purchases-made: (+ (get purchases-made activity) u1),
        last-active-block: stacks-block-height 
      }))
    (ok true)
  )
)

(define-public (claim-reputation-reward)
  (let ((caller tx-sender)
        (reputation (default-to u0 (map-get? member-reputation caller)))
        (reward-amount (get-reputation-reward reputation)))
    (asserts! (default-to false (map-get? members caller)) err-not-member)
    (asserts! (> reward-amount u0) err-insufficient-reputation)
    (asserts! (>= (stx-get-balance (as-contract tx-sender)) reward-amount) err-insufficient-votes)
    (try! (as-contract (stx-transfer? reward-amount tx-sender caller)))
    (ok reward-amount)
  )
)

(define-private (get-reputation-reward (reputation uint))
  (if (>= reputation reputation-tier-gold)
    u100000
    (if (>= reputation reputation-tier-silver)
      u50000
      (if (>= reputation reputation-tier-bronze)
        u25000
        u0)))
)

(define-read-only (get-member-reputation (member principal))
  (default-to u0 (map-get? member-reputation member))
)

(define-read-only (get-member-activity (member principal))
  (map-get? member-activity member)
)

(define-read-only (get-reputation-tier (member principal))
  (let ((reputation (get-member-reputation member)))
    (if (>= reputation reputation-tier-gold) "gold"
      (if (>= reputation reputation-tier-silver) "silver"
        (if (>= reputation reputation-tier-bronze) "bronze" "none"))))
)

(define-read-only (calculate-member-score (member principal))
  (let ((reputation (get-member-reputation member))
        (activity (get-member-activity member)))
    (match activity
      some-activity (+ reputation 
                      (* (get proposals-created some-activity) u10)
                      (* (get votes-cast some-activity) u2)
                      (get purchases-made some-activity))
      reputation))
)


(define-map delegations 
  principal 
  { 
    delegate-to: (optional principal),
    delegation-count: uint,
    delegated-by: (list 10 principal)
  }
)

(define-public (delegate-vote (delegate-to principal))
  (let (
    (caller tx-sender)
    (current-delegation (default-to { delegate-to: none, delegation-count: u0, delegated-by: (list) } 
                                     (map-get? delegations caller)))
    (delegate-info (default-to { delegate-to: none, delegation-count: u0, delegated-by: (list) }
                                (map-get? delegations delegate-to)))
  )
    (asserts! (default-to false (map-get? members caller)) err-not-member)
    (asserts! (default-to false (map-get? members delegate-to)) err-not-member)
    (asserts! (not (is-eq caller delegate-to)) err-cannot-delegate-self)
    (asserts! (< (len (get delegated-by delegate-info)) delegation-limit) err-invalid-delegation)
    
    (map-set delegations caller (merge current-delegation { delegate-to: (some delegate-to) }))
    (map-set delegations delegate-to 
      (merge delegate-info { 
        delegation-count: (+ (get delegation-count delegate-info) u1),
        delegated-by: (unwrap! (as-max-len? (append (get delegated-by delegate-info) caller) u10) err-invalid-delegation)
      }))
    (ok true)
  )
)

(define-public (undelegate-vote)
  (let (
    (caller tx-sender)
    (current-delegation (unwrap! (map-get? delegations caller) err-invalid-delegation))
    (delegate-principal (unwrap! (get delegate-to current-delegation) err-invalid-delegation))
    (delegate-info (unwrap! (map-get? delegations delegate-principal) err-invalid-delegation))
  )
    (asserts! (default-to false (map-get? members caller)) err-not-member)
    
    (map-set delegations caller (merge current-delegation { delegate-to: none }))
    (map-set delegations delegate-principal 
      (merge delegate-info { 
        delegation-count: (if (> (get delegation-count delegate-info) u0) 
                            (- (get delegation-count delegate-info) u1) 
                            u0)
      }))
    (ok true)
  )
)

(define-read-only (get-voting-power (member principal))
  (let ((delegation-info (default-to { delegate-to: none, delegation-count: u0, delegated-by: (list) }
                                      (map-get? delegations member))))
    (+ u1 (get delegation-count delegation-info)))
)

(define-read-only (get-delegation-info (member principal))
  (map-get? delegations member)
)

(define-read-only (is-delegated-to (delegate principal) (member principal))
  (let ((delegation-info (map-get? delegations member)))
    (match delegation-info
      info (is-eq (get delegate-to info) (some delegate))
      false))
)

(define-public (contribute-to-dividend-pool (amount uint))
  (let ((caller tx-sender))
    (asserts! (is-eq caller contract-owner) err-owner-only)
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    (var-set dividend-pool (+ (var-get dividend-pool) amount))
    (ok true)
  )
)

(define-public (claim-dividend)
  (let (
    (caller tx-sender)
    (blocks-since-last (- stacks-block-height (var-get last-dividend-block)))
    (member-score (calculate-member-score caller))
    (dividend-amount (calculate-dividend-share caller))
    (last-claim (default-to u0 (map-get? dividend-claims caller)))
  )
    (asserts! (default-to false (map-get? members caller)) err-not-member)
    (asserts! (>= blocks-since-last dividend-period-blocks) err-dividend-not-available)
    (asserts! (>= member-score minimum-activity-score) err-below-minimum-activity)
    (asserts! (> dividend-amount u0) err-dividend-not-available)
    (asserts! (not (is-eq last-claim (var-get last-dividend-block))) err-already-voted)
    
    (try! (as-contract (stx-transfer? dividend-amount tx-sender caller)))
    (map-set dividend-claims caller (var-get last-dividend-block))
    (var-set dividend-pool (- (var-get dividend-pool) dividend-amount))
    (ok dividend-amount)
  )
)

(define-public (reset-dividend-period)
  (let ((blocks-since-last (- stacks-block-height (var-get last-dividend-block))))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= blocks-since-last dividend-period-blocks) err-dividend-not-available)
    (var-set last-dividend-block stacks-block-height)
    (ok true)
  )
)

(define-private (calculate-dividend-share (member principal))
  (let (
    (member-score (calculate-member-score member))
    (pool-size (var-get dividend-pool))
    (estimated-total-score u10000)
  )
    (if (>= member-score minimum-activity-score)
      (/ (* pool-size member-score) estimated-total-score)
      u0)
  )
)

(define-read-only (get-dividend-pool)
  (var-get dividend-pool)
)

(define-read-only (get-next-dividend-block)
  (+ (var-get last-dividend-block) dividend-period-blocks)
)

(define-read-only (get-member-dividend-estimate (member principal))
  (calculate-dividend-share member)
)

(define-read-only (has-claimed-dividend (member principal))
  (is-eq (default-to u0 (map-get? dividend-claims member)) (var-get last-dividend-block))
)