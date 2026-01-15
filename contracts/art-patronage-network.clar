;; Art Patronage Network Smart Contract
;; A decentralized platform for crowdfunding artists with royalty sharing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-campaign-ended (err u104))
(define-constant err-campaign-not-ended (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-invalid-amount (err u107))
(define-constant err-campaign-active (err u108))
(define-constant err-no-royalties (err u109))
(define-constant err-invalid-percentage (err u110))
(define-constant err-min-contribution (err u111))
(define-constant err-campaign-not-active (err u112))
(define-constant err-goal-not-reached (err u113))

;; Data Variables
(define-data-var artist-count uint u0)
(define-data-var campaign-count uint u0)
(define-data-var revenue-report-count uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee

;; Data Maps

;; Artist profile storage
(define-map artists
  principal
  {
    artist-id: uint,
    name: (string-ascii 100),
    bio: (string-ascii 500),
    portfolio-url: (string-ascii 200),
    registered-at: uint,
    total-raised: uint,
    total-revenue-shared: uint,
    active: bool
  }
)

;; Campaign details
(define-map campaigns
  uint ;; campaign-id
  {
    artist: principal,
    funding-goal: uint,
    minimum-contribution: uint,
    royalty-percentage: uint,
    start-block: uint,
    end-block: uint,
    total-contributed: uint,
    patron-count: uint,
    status: (string-ascii 20), ;; "active", "funded", "ended"
    funds-claimed: bool
  }
)

;; Track individual patron contributions per campaign
(define-map contributions
  { campaign-id: uint, patron: principal }
  {
    amount: uint,
    contributed-at: uint,
    royalty-share: uint ;; calculated share in basis points
  }
)

;; Track patron's royalty earnings
(define-map patron-royalties
  { artist: principal, patron: principal }
  {
    total-earned: uint,
    withdrawn: uint,
    pending: uint
  }
)

;; Revenue reports submitted by artists
(define-map revenue-reports
  uint ;; report-id
  {
    artist: principal,
    campaign-id: uint,
    revenue-amount: uint,
    reported-at: uint,
    distributed: bool,
    description: (string-ascii 200)
  }
)

;; Track total contributions per artist
(define-map artist-total-contributions
  principal
  uint
)

;; Track campaign ID by artist
(define-map artist-campaigns
  { artist: principal, index: uint }
  uint
)

;; Track patron's campaigns
(define-map patron-campaign-list
  { patron: principal, index: uint }
  uint
)

;; Read-only functions

(define-read-only (get-artist (artist-address principal))
  (map-get? artists artist-address)
)

(define-read-only (get-campaign (campaign-id uint))
  (map-get? campaigns campaign-id)
)

(define-read-only (get-contribution (campaign-id uint) (patron principal))
  (map-get? contributions { campaign-id: campaign-id, patron: patron })
)

(define-read-only (get-patron-royalties (artist principal) (patron principal))
  (map-get? patron-royalties { artist: artist, patron: patron })
)

(define-read-only (get-revenue-report (report-id uint))
  (map-get? revenue-reports report-id)
)

(define-read-only (get-artist-count)
  (ok (var-get artist-count))
)

(define-read-only (get-campaign-count)
  (ok (var-get campaign-count))
)

(define-read-only (get-platform-fee)
  (ok (var-get platform-fee-percentage))
)

(define-read-only (calculate-royalty-share (contribution-amount uint) (total-contributions uint) (royalty-percentage uint))
  (if (is-eq total-contributions u0)
    (ok u0)
    (ok (/ (* (* contribution-amount royalty-percentage) u10000) (* total-contributions u100)))
  )
)

(define-read-only (get-patron-pending-royalties (artist principal) (patron principal))
  (match (map-get? patron-royalties { artist: artist, patron: patron })
    royalty-data (ok (get pending royalty-data))
    (ok u0)
  )
)

;; Public functions

;; Register new artist profile
(define-public (register-artist (name (string-ascii 100)) (bio (string-ascii 500)) (portfolio-url (string-ascii 200)))
  (let
    (
      (artist-address tx-sender)
      (new-id (+ (var-get artist-count) u1))
    )
    (asserts! (is-none (map-get? artists artist-address)) err-already-exists)
    (map-set artists
      artist-address
      {
        artist-id: new-id,
        name: name,
        bio: bio,
        portfolio-url: portfolio-url,
        registered-at: stacks-block-height,
        total-raised: u0,
        total-revenue-shared: u0,
        active: true
      }
    )
    (var-set artist-count new-id)
    (ok new-id)
  )
)

;; Launch crowdfunding campaign
(define-public (launch-campaign 
    (funding-goal uint) 
    (minimum-contribution uint) 
    (royalty-percentage uint) 
    (duration-blocks uint)
  )
  (let
    (
      (artist-address tx-sender)
      (new-campaign-id (+ (var-get campaign-count) u1))
      (end-block (+ stacks-block-height duration-blocks))
    )
    (asserts! (is-some (map-get? artists artist-address)) err-not-found)
    (asserts! (> funding-goal u0) err-invalid-amount)
    (asserts! (> minimum-contribution u0) err-invalid-amount)
    (asserts! (and (> royalty-percentage u0) (<= royalty-percentage u50)) err-invalid-percentage)
    (asserts! (> duration-blocks u0) err-invalid-amount)
    
    (map-set campaigns
      new-campaign-id
      {
        artist: artist-address,
        funding-goal: funding-goal,
        minimum-contribution: minimum-contribution,
        royalty-percentage: royalty-percentage,
        start-block: stacks-block-height,
        end-block: end-block,
        total-contributed: u0,
        patron-count: u0,
        status: "active",
        funds-claimed: false
      }
    )
    (var-set campaign-count new-campaign-id)
    (ok new-campaign-id)
  )
)

;; Contribute to artist campaign
(define-public (contribute-to-campaign (campaign-id uint) (amount uint))
  (let
    (
      (patron-address tx-sender)
      (campaign-data (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (current-contribution (get amount (default-to { amount: u0, contributed-at: u0, royalty-share: u0 } 
        (map-get? contributions { campaign-id: campaign-id, patron: patron-address }))))
      (new-total (+ current-contribution amount))
      (campaign-total (+ (get total-contributed campaign-data) amount))
    )
    (asserts! (is-eq (get status campaign-data) "active") err-campaign-not-active)
    (asserts! (< stacks-block-height (get end-block campaign-data)) err-campaign-ended)
    (asserts! (>= amount (get minimum-contribution campaign-data)) err-min-contribution)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount patron-address (as-contract tx-sender)))
    
    ;; Update contribution record
    (map-set contributions
      { campaign-id: campaign-id, patron: patron-address }
      {
        amount: new-total,
        contributed-at: stacks-block-height,
        royalty-share: u0 ;; Will be calculated when campaign ends
      }
    )
    
    ;; Update campaign totals
    (map-set campaigns
      campaign-id
      (merge campaign-data {
        total-contributed: campaign-total,
        patron-count: (if (is-eq current-contribution u0) 
          (+ (get patron-count campaign-data) u1)
          (get patron-count campaign-data)
        )
      })
    )
    
    (ok true)
  )
)

;; Finalize campaign and calculate royalty shares
(define-public (finalize-campaign (campaign-id uint))
  (let
    (
      (campaign-data (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (artist-address (get artist campaign-data))
    )
    (asserts! (>= stacks-block-height (get end-block campaign-data)) err-campaign-active)
    (asserts! (is-eq (get status campaign-data) "active") err-campaign-not-active)
    
    ;; Update campaign status
    (map-set campaigns
      campaign-id
      (merge campaign-data {
        status: (if (>= (get total-contributed campaign-data) (get funding-goal campaign-data))
          "funded"
          "ended"
        )
      })
    )
    
    ;; Update artist total raised
    (match (map-get? artists artist-address)
      artist-data
      (map-set artists
        artist-address
        (merge artist-data {
          total-raised: (+ (get total-raised artist-data) (get total-contributed campaign-data))
        })
      )
      false
    )
    
    (ok true)
  )
)

;; Artist claims campaign funds
(define-public (claim-campaign-funds (campaign-id uint))
  (let
    (
      (campaign-data (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (artist-address tx-sender)
      (total-amount (get total-contributed campaign-data))
    )
    (asserts! (is-eq artist-address (get artist campaign-data)) err-unauthorized)
    (asserts! (is-eq (get status campaign-data) "funded") err-goal-not-reached)
    (asserts! (not (get funds-claimed campaign-data)) err-already-exists)
    
    ;; Transfer funds to artist
    (try! (as-contract (stx-transfer? total-amount tx-sender artist-address)))
    
    ;; Mark funds as claimed
    (map-set campaigns
      campaign-id
      (merge campaign-data { funds-claimed: true })
    )
    
    (ok total-amount)
  )
)

;; Artist submits revenue report
(define-public (submit-revenue-report (campaign-id uint) (revenue-amount uint) (description (string-ascii 200)))
  (let
    (
      (artist-address tx-sender)
      (campaign-data (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (new-report-id (+ (var-get revenue-report-count) u1))
    )
    (asserts! (is-eq artist-address (get artist campaign-data)) err-unauthorized)
    (asserts! (is-eq (get status campaign-data) "funded") err-campaign-not-active)
    (asserts! (> revenue-amount u0) err-invalid-amount)
    
    ;; Artist deposits revenue to contract
    (try! (stx-transfer? revenue-amount artist-address (as-contract tx-sender)))
    
    ;; Create revenue report
    (map-set revenue-reports
      new-report-id
      {
        artist: artist-address,
        campaign-id: campaign-id,
        revenue-amount: revenue-amount,
        reported-at: stacks-block-height,
        distributed: false,
        description: description
      }
    )
    
    (var-set revenue-report-count new-report-id)
    (ok new-report-id)
  )
)

;; Distribute royalties to a patron
(define-public (distribute-royalty-to-patron (report-id uint) (patron principal))
  (let
    (
      (report-data (unwrap! (map-get? revenue-reports report-id) err-not-found))
      (campaign-id (get campaign-id report-data))
      (campaign-data (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (contribution-data (unwrap! (map-get? contributions { campaign-id: campaign-id, patron: patron }) err-not-found))
      (total-contributed (get total-contributed campaign-data))
      (patron-contribution (get amount contribution-data))
      (royalty-percentage (get royalty-percentage campaign-data))
      (revenue-amount (get revenue-amount report-data))
      (patron-royalty (/ (* (* revenue-amount royalty-percentage) patron-contribution) (* u100 total-contributed)))
      (artist-address (get artist report-data))
      (current-royalties (default-to 
        { total-earned: u0, withdrawn: u0, pending: u0 }
        (map-get? patron-royalties { artist: artist-address, patron: patron })
      ))
    )
    (asserts! (> patron-royalty u0) err-invalid-amount)
    
    ;; Update patron royalties
    (map-set patron-royalties
      { artist: artist-address, patron: patron }
      {
        total-earned: (+ (get total-earned current-royalties) patron-royalty),
        withdrawn: (get withdrawn current-royalties),
        pending: (+ (get pending current-royalties) patron-royalty)
      }
    )
    
    (ok patron-royalty)
  )
)

;; Patron withdraws accumulated royalties
(define-public (withdraw-royalties (artist principal))
  (let
    (
      (patron-address tx-sender)
      (royalty-data (unwrap! (map-get? patron-royalties { artist: artist, patron: patron-address }) err-not-found))
      (pending-amount (get pending royalty-data))
    )
    (asserts! (> pending-amount u0) err-no-royalties)
    
    ;; Transfer royalties to patron
    (try! (as-contract (stx-transfer? pending-amount tx-sender patron-address)))
    
    ;; Update royalty record
    (map-set patron-royalties
      { artist: artist, patron: patron-address }
      (merge royalty-data {
        withdrawn: (+ (get withdrawn royalty-data) pending-amount),
        pending: u0
      })
    )
    
    (ok pending-amount)
  )
)

;; Update artist profile
(define-public (update-artist-profile (name (string-ascii 100)) (bio (string-ascii 500)) (portfolio-url (string-ascii 200)))
  (let
    (
      (artist-address tx-sender)
      (artist-data (unwrap! (map-get? artists artist-address) err-not-found))
    )
    (map-set artists
      artist-address
      (merge artist-data {
        name: name,
        bio: bio,
        portfolio-url: portfolio-url
      })
    )
    (ok true)
  )
)

;; Deactivate artist profile
(define-public (deactivate-artist)
  (let
    (
      (artist-address tx-sender)
      (artist-data (unwrap! (map-get? artists artist-address) err-not-found))
    )
    (map-set artists
      artist-address
      (merge artist-data { active: false })
    )
    (ok true)
  )
)

;; Admin function to update platform fee
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-percentage)
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

;; title: art-patronage-network
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

