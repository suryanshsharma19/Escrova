# Escrova - Use Case Diagram

Rules followed from "Basic Elements of a Use Case Diagram": actors, ovals for use cases, a system boundary rectangle, association lines, dotted `<<include>>` (base to included) and `<<extend>>` (extending to base) arrows, generalization between actors, verb-based names, and a secondary actor for the external system.

```mermaid
%%{init: {"flowchart": {"curve": "basis", "nodeSpacing": 30, "rankSpacing": 90}}}%%
flowchart LR

  %% ---------- ACTORS ----------
  User["🧍<br/><b>User</b>"]
  Client["🧍<br/><b>Client</b>"]
  Freelancer["🧍<br/><b>Freelancer</b>"]
  Admin["🧍<br/><b>Admin</b>"]
  Razorpay["🏦<br/><b>Razorpay</b><br/>(external system)"]

  %% ---------- SYSTEM BOUNDARY ----------
  subgraph SYS["Escrova - Freelance Escrow Marketplace"]
    %% common
    UC1([Register])
    UC2([Login])
    UC3([Chat on Contract])
    UC4([View Notifications])

    %% client
    UC5([Post Job])
    UC6([Hire Freelancer])
    UC7([Fund Contract])
    UC8([Pay via Razorpay])
    UC9([Approve Milestone])
    UC10([Release Payment])
    UC11([Request Changes])

    %% freelancer
    UC12([Browse Jobs])
    UC13([Send Proposal])
    UC14([Submit Milestone])
    UC15([Withdraw Earnings])

    %% shared
    UC16([Raise Dispute])

    %% admin
    UC17([Resolve Dispute])
    UC18([Refund Payment])
    UC19([View Ledger])
  end

  %% ---------- GENERALIZATION (Client, Freelancer, Admin are Users) ----------
  Client --> User
  Freelancer --> User
  Admin --> User

  %% ---------- ASSOCIATIONS ----------
  User --- UC1
  User --- UC2
  User --- UC3
  User --- UC4

  Client --- UC5
  Client --- UC6
  Client --- UC7
  Client --- UC9
  Client --- UC11
  Client --- UC16

  Freelancer --- UC12
  Freelancer --- UC13
  Freelancer --- UC14
  Freelancer --- UC15
  Freelancer --- UC16

  Admin --- UC17
  Admin --- UC19

  UC8 --- Razorpay
  UC18 --- Razorpay

  %% ---------- INCLUDE (base --> included) ----------
  UC5 -. «include» .-> UC2
  UC13 -. «include» .-> UC2
  UC7 -. «include» .-> UC8
  UC9 -. «include» .-> UC10
  UC15 -. «include» .-> UC2

  %% ---------- EXTEND (extending --> base) ----------
  UC11 -. «extend» .-> UC9
  UC16 -. «extend» .-> UC9
  UC18 -. «extend» .-> UC17

  %% edges 0-2 = generalization (blue); dotted = include / extend
  linkStyle 0,1,2 stroke:#1d4ed8,stroke-width:3px

  classDef actor fill:none,stroke:none,color:#0f172a,font-size:15px
  classDef usecase fill:#fef9c3,stroke:#a16207,color:#0f172a
  classDef ext fill:#e0f2fe,stroke:#0369a1,color:#0f172a
  class User,Client,Freelancer,Admin actor
  class Razorpay ext
  class UC1,UC2,UC3,UC4,UC5,UC6,UC7,UC8,UC9,UC10,UC11,UC12,UC13,UC14,UC15,UC16,UC17,UC18,UC19 usecase
  style SYS fill:#f8fafc,stroke:#1e293b,stroke-width:2px
```

## Legend

| In the diagram | Meaning |
|---|---|
| Person icon with name | Actor (Client, Freelancer, Admin are primary; Razorpay is a secondary external system) |
| Yellow oval inside the big box | Use case; the box is the system boundary "Escrova" |
| Plain line | Association between actor and use case |
| Dotted arrow `<<include>>` | Base use case always uses the included one |
| Dotted arrow `<<extend>>` | Optional or conditional use case, pointing to the base |
| Thick blue arrow | Generalization: Client, Freelancer and Admin are kinds of User |

## Notes

- Mermaid has no stick figure or hollow-triangle arrowhead, so actors use a person icon and generalization is a thick blue arrow.
- Common use cases (Register, Login, Chat, Notifications) sit on the generic User actor, so Client, Freelancer and Admin inherit them.
- Login is drawn as included by only four actions to keep the diagram clean; in the real system every action needs it.
