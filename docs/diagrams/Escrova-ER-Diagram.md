# Escrova - ER Diagram (Chen notation)

Drawn with the rules from "How to Prepare ER Diagram": rectangle = entity, double rectangle = weak entity, diamond = relationship, ellipse = attribute, underlined = key attribute, double ellipse = multivalued, dashed ellipse = derived, ellipse with child ellipses = composite. Role-based login is modelled as a `role` attribute on USERS.

```mermaid
%%{init: {"flowchart": {"curve": "basis", "nodeSpacing": 22, "rankSpacing": 55, "htmlLabels": true}}}%%
flowchart LR

  %% ---------- ENTITIES (rectangles) ----------
  USERS[USERS]
  JOBS[JOBS]
  PROPOSALS[PROPOSALS]
  CONTRACTS[CONTRACTS]
  MILESTONES[[MILESTONES]]
  LEDGER[LEDGER_ENTRIES]
  MESSAGES[MESSAGES]
  NOTIFS[NOTIFICATIONS]

  %% ---------- RELATIONSHIPS (diamonds) ----------
  rPosts{Posts}
  rSubmits{Submits}
  rReceives{Receives}
  rAccepted{Accepted into}
  rHires{Hires as client}
  rWorks{Works on as freelancer}
  rHas{Has}
  rRecords{Records}
  rWallet{Credits wallet of}
  rSettles{Settles}
  rChat{Chat in}
  rSends{Sends}
  rNotified{Gets}

  USERS ---|1| rPosts ---|N| JOBS
  USERS ---|1| rSubmits ---|N| PROPOSALS
  JOBS ---|1| rReceives ---|N| PROPOSALS
  PROPOSALS ---|1| rAccepted ---|0..1| CONTRACTS
  USERS ---|1| rHires ---|N| CONTRACTS
  USERS ---|1| rWorks ---|N| CONTRACTS
  CONTRACTS ===|1| rHas ===|N| MILESTONES
  CONTRACTS ---|1| rRecords ---|N| LEDGER
  USERS ---|1| rWallet ---|N| LEDGER
  MILESTONES ---|1| rSettles ---|N| LEDGER
  CONTRACTS ---|1| rChat ---|N| MESSAGES
  USERS ---|1| rSends ---|N| MESSAGES
  USERS ---|1| rNotified ---|N| NOTIFS

  %% ---------- USERS attributes ----------
  u_id([<u>user_id</u>]) --- USERS
  u_email([email]) --- USERS
  u_pw([password_hash]) --- USERS
  u_role([role]) --- USERS
  u_en([enabled]) --- USERS
  u_cr([created_at]) --- USERS
  u_skills(((skills))) --- USERS
  u_wallet([wallet_balance]) --- USERS
  u_profile([profile]) --- USERS
  u_pn([display_name]) --- u_profile
  u_ph([headline]) --- u_profile
  u_pr([hourly_rate_paise]) --- u_profile

  %% ---------- JOBS attributes ----------
  j_id([<u>job_id</u>]) --- JOBS
  j_title([title]) --- JOBS
  j_desc([description]) --- JOBS
  j_budget([budget_paise]) --- JOBS
  j_dead([deadline]) --- JOBS
  j_status([status]) --- JOBS
  j_skills(((skills_required))) --- JOBS

  %% ---------- PROPOSALS attributes ----------
  p_id([<u>proposal_id</u>]) --- PROPOSALS
  p_cover([cover_letter]) --- PROPOSALS
  p_price([price_paise]) --- PROPOSALS
  p_days([duration_days]) --- PROPOSALS
  p_status([status]) --- PROPOSALS

  %% ---------- CONTRACTS attributes ----------
  c_id([<u>contract_id</u>]) --- CONTRACTS
  c_total([total_paise]) --- CONTRACTS
  c_fee([platform_fee_bps]) --- CONTRACTS
  c_escrow([escrow_balance_paise]) --- CONTRACTS
  c_status([status]) --- CONTRACTS
  c_funded([funded_at]) --- CONTRACTS
  c_pay([payment]) --- CONTRACTS
  c_ord([razorpay_order_id]) --- c_pay
  c_pid([razorpay_payment_id]) --- c_pay

  %% ---------- MILESTONES attributes (weak entity) ----------
  m_seq([<u>seq_no</u>]) --- MILESTONES
  m_title([title]) --- MILESTONES
  m_amt([amount_paise]) --- MILESTONES
  m_due([due_date]) --- MILESTONES
  m_status([status]) --- MILESTONES
  m_rev([revision_count]) --- MILESTONES
  m_sub(((submissions))) --- MILESTONES
  m_disp([dispute]) --- MILESTONES
  m_d1([raised_by]) --- m_disp
  m_d2([reason]) --- m_disp
  m_d3([resolution]) --- m_disp
  m_d4([resolved_at]) --- m_disp

  %% ---------- LEDGER_ENTRIES attributes ----------
  l_id([<u>entry_id</u>]) --- LEDGER
  l_txn([txn_id]) --- LEDGER
  l_acc([account_type]) --- LEDGER
  l_type([entry_type]) --- LEDGER
  l_amt([amount_paise]) --- LEDGER
  l_cr([created_at]) --- LEDGER

  %% ---------- MESSAGES attributes ----------
  ms_id([<u>message_id</u>]) --- MESSAGES
  ms_body([body]) --- MESSAGES
  ms_sent([sent_at]) --- MESSAGES

  %% ---------- NOTIFICATIONS attributes ----------
  n_id([<u>notification_id</u>]) --- NOTIFS
  n_type([type]) --- NOTIFS
  n_title([title]) --- NOTIFS
  n_body([body]) --- NOTIFS
  n_read([is_read]) --- NOTIFS
  n_cr([created_at]) --- NOTIFS

  %% ---------- STYLES ----------
  classDef entity fill:#dbeafe,stroke:#1d4ed8,stroke-width:2px,color:#0f172a,font-weight:bold
  classDef weak fill:#dbeafe,stroke:#1d4ed8,stroke-width:4px,color:#0f172a,font-weight:bold
  classDef rel fill:#dcfce7,stroke:#15803d,stroke-width:2px,color:#0f172a
  classDef ident fill:#bbf7d0,stroke:#15803d,stroke-width:6px,color:#0f172a
  classDef attr fill:#fef9c3,stroke:#a16207,color:#0f172a
  classDef multi fill:#fef3c7,stroke:#b45309,stroke-width:3px,color:#0f172a
  classDef derived fill:#fef9c3,stroke:#a16207,stroke-dasharray:5 4,color:#0f172a

  class USERS,JOBS,PROPOSALS,CONTRACTS,LEDGER,MESSAGES,NOTIFS entity
  class MILESTONES weak
  class rPosts,rSubmits,rReceives,rAccepted,rHires,rWorks,rRecords,rWallet,rSettles,rChat,rSends,rNotified rel
  class rHas ident
  class u_id,u_email,u_pw,u_role,u_en,u_cr,u_profile,u_pn,u_ph,u_pr,j_id,j_title,j_desc,j_budget,j_dead,j_status,p_id,p_cover,p_price,p_days,p_status,c_id,c_total,c_fee,c_escrow,c_status,c_funded,c_pay,c_ord,c_pid,m_seq,m_title,m_amt,m_due,m_status,m_rev,m_disp,m_d1,m_d2,m_d3,m_d4,l_id,l_txn,l_acc,l_type,l_amt,l_cr,ms_id,ms_body,ms_sent,n_id,n_type,n_title,n_body,n_read,n_cr attr
  class u_skills,j_skills,m_sub multi
  class u_wallet derived
```

## Legend

| Symbol in diagram | Meaning |
|---|---|
| Blue rectangle | Strong entity |
| Blue double-border rectangle | Weak entity (MILESTONES, depends on CONTRACTS) |
| Green diamond | Relationship, with cardinality (1, N, 0..1) on its lines |
| Thick green diamond with thick lines | Identifying relationship (Mermaid has no double diamond) |
| Yellow ellipse, underlined | Key attribute (partial key for the weak entity) |
| Orange double-border circle | Multivalued attribute (skills, skills_required, submissions) |
| Dashed ellipse | Derived attribute (wallet_balance, summed from ledger rows) |
| Ellipse with child ellipses | Composite attribute (profile, payment, dispute) |

## Notes

- Mermaid cannot draw a true double ellipse, double diamond or underlined-dashed partial key, so these are approximated with thicker borders, a double circle and a dashed border.
- Only MILESTONES is drawn as weak, because it cannot exist without its contract and is numbered per contract (seq_no). In the physical table it still has a surrogate id.
- JOBS to CONTRACTS is not drawn as its own diamond, because it is already implied by JOBS - PROPOSALS - CONTRACTS (removing redundant relationships, as the guide says).
- Cross-service ids (for example client_id) are plain relationships here, since the 8-table design lives in one marketplace-service schema plus users and chat.
