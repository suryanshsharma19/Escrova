# User Guide

How to use EscrowHire, organised by role.

## 1. Overview
EscrowHire protects both sides of a freelance job:
- **Clients** pay up front into escrow; money is only released when they approve the work.
- **Freelancers** know the money is already secured before they start.

## 2. Getting Started
1. Open the site and click **Register**.
2. Choose your role: **Client** (I want to hire) or **Freelancer** (I want to work).
3. Enter your email and a strong password. Log in.
4. Freelancers: complete your profile (headline, skills, rate, bio) so clients can evaluate you.

## 3. For Clients

### 3.1 Post a job
**Jobs → Post a job**: title, description, budget, skills, deadline. The job appears as **OPEN**.

### 3.2 Review proposals and hire
1. Open your job; review each proposal (price, duration, cover letter, profile).
2. Click **Accept** on the best one.
3. Define the **milestones**: for each, give a title, description, **acceptance criteria**, amount and due date. The milestone amounts must add up to the agreed price.
4. Confirm. A contract is created in **Pending funding**.

> Tip: clear acceptance criteria prevent disputes. Be specific ("responsive on mobile", "source code in GitHub").

### 3.3 Fund the contract
1. On the contract page click **Fund escrow**.
2. Pay in the Razorpay window.
3. The contract becomes **Active** automatically once payment is confirmed. You do not need to refresh.

Your money is now held in escrow. The freelancer cannot withdraw it until you approve a milestone.

### 3.4 Review work
When a milestone is submitted you get a notification. Open the milestone and review the message, links and files, then choose:
| Action | What happens |
|---|---|
| **Approve** | The milestone amount is released to the freelancer (minus the platform fee) |
| **Request changes** | Add feedback; the freelancer revises and resubmits (maximum 3 rounds) |
| **Dispute** | The milestone is frozen and an admin reviews it |

If you do not respond within **7 days**, the submission is approved automatically.

### 3.5 Cancel a contract
Open the contract → **Cancel**. Any money still in escrow is refunded to your original payment method. Milestones already approved and released are not reversed.

## 4. For Freelancers

### 4.1 Find work and apply
**Jobs**: search and filter, open a job, click **Send proposal** with a cover letter, price and duration. One proposal per job. You can withdraw it until the client accepts.

### 4.2 Work on a contract
1. When hired, you are notified. The contract shows **Pending funding** until the client pays.
2. Once **Active**, open a milestone and click **Start**.
3. When finished, click **Submit for review**: add a message and links (or files).
4. If changes are requested, read the feedback, fix and resubmit.

### 4.3 Get paid
After approval the amount (minus the platform fee, default 10%) appears in your **Wallet**. Use **Withdraw** to request a payout.

> In this demo version, withdrawals are simulated and do not move real money.

### 4.4 Disputes
If you believe a client is rejecting valid work, use **Dispute** on the milestone and explain why. Keep communication and deliverables on the platform so the admin can review the evidence.

## 5. For Admins
- **Disputes:** open the list, review the milestone's criteria, submissions, activity timeline and chat history, then choose **Release to freelancer**, **Refund client**, or **Split** (enter the amount for the freelancer). Add a note; both parties are notified.
- **Ledger:** view all money movements; the reconciliation total must be **0**.
- **Users and contracts:** overview of platform activity.

## 6. Chat and Notifications
- Every contract has a **private chat** between the client and the freelancer. Messages are delivered instantly and stored.
- The bell icon shows live notifications (new proposals, funding, submissions, approvals, payments, disputes). Click to jump to the item; use **Mark all as read** to clear.

## 7. Testing Payments

The platform runs in Razorpay **test mode**. **No real money is charged.** Use Razorpay's published test payment details (check Razorpay's current test-mode documentation for the latest values):
- Test card: use the test card numbers listed in Razorpay's docs, any future expiry date, any 3-digit CVV, and any name. Use the documented OTP or success flow for the test bank page.
- Test UPI: use the success test VPA given in Razorpay's docs.
- To test a failed payment, use the failure test details from the same docs.

Write your chosen test details here for your team after confirming them in Razorpay's documentation:

| Method | Value |
|---|---|
| Card (success) | _fill from Razorpay docs_ |
| UPI (success) | _fill from Razorpay docs_ |
| Card/UPI (failure) | _fill from Razorpay docs_ |

## 8. Status Reference

| Contract | Meaning |
|---|---|
| Pending funding | Waiting for the client's payment |
| Active | Funded; work in progress |
| In dispute | A milestone is under admin review |
| Completed | All milestones released |
| Cancelled | Ended; unreleased money refunded |

| Milestone | Meaning |
|---|---|
| Pending | Not started |
| In progress | Freelancer is working |
| Submitted | Waiting for client review |
| Approved | Accepted; payment being released |
| Released | Freelancer has been paid |
| Disputed | Frozen until an admin decides |
| Refunded / Cancelled | Money returned to the client / milestone ended |

## 9. FAQ

**When does my money leave escrow?** Only when you approve a milestone (or 7 days pass after a submission with no response), or an admin decides a dispute.

**What if I paid but the contract is still "Pending funding"?** Confirmation arrives from the payment provider and normally takes seconds. If it takes more than a few minutes, contact support with your payment reference.

**Can I get a refund?** Yes, for money still in escrow: cancel the contract, or request a dispute resolution.

**How much is the fee?** The platform fee (default 10% of each released milestone) is shown on the contract before you accept.

**Is my card data stored?** No. Payment details are entered in Razorpay's secure window; the platform never sees or stores card numbers.
