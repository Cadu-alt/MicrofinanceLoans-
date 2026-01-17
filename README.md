# MicrofinanceLoans Smart Contract

## Overview
MicrofinanceLoans enables small business lending on Stacks using Clarity with transparent terms, flexible repayment, and automated payment tracking. It manages lending pools and facilitates capital access for underserved entrepreneurs.

## Features
- **Loan Application System**: Streamlined application and underwriting process
- **Credit Scoring**: Minimum 500 credit score requirement for approval
- **Flexible Terms**: Configurable interest rates (max 30% annual) and terms (max 60 months)
- **Automated Calculations**: Interest and monthly payment calculations
- **Payment Tracking**: Complete payment history per loan
- **Default Management**: 90-day grace period before default marking
- **Lending Pool**: Pool-based fund allocation and management
- **Safe Transfers**: Protected STX transfer mechanisms

## Security Features
- Role-Based Access Control (RBAC) with distinct responsibilities
- Credit score verification (minimum 500)
- Loan amount limits (100k - 1B STX)
- Interest rate caps (max 30% annual)
- Term limits (max 60 months)
- Safe STX transfer pattern with validation
- Pausable mechanism for emergency situations
- Complete payment and loan history tracking
- Default management with grace period

## Contract Functions

### Admin Functions
- `register-lender(name)`: Register lender
- `register-borrower(name, initial-credit-score)`: Register borrower
- `deactivate-lender(lender)`: Deactivate lender
- `transfer-admin(new-admin)`: Transfer admin privileges

### Borrower Functions
- `request-loan(lender, loan-amount, interest-rate, term-months)`: Apply for loan
- `make-payment(loan-id, payment-amount)`: Submit loan payment

### Lender Functions
- `approve-loan(loan-id)`: Approve loan application
- `disburse-loan(loan-id)`: Release approved loan funds

### Read-Only Functions
- `get-lender(lender)`: View lender info
- `get-borrower(borrower)`: View borrower info
- `get-loan(loan-id)`: View loan details
- `get-reserve-fund()`: Check lending pool balance
- `get-total-disbursed()`: Total loans disbursed
- `calculate-monthly-payment(principal, interest, term)`: Calculate payment

## Testing Recommendations
- Verify loan application flow
- Test credit score verification
- Validate interest and payment calculations
- Test lending pool management
- Verify default marking after 90-day grace
- Test payment history tracking
- Validate role-based access control

## Deployment Checklist
- [ ] Configure admin address
- [ ] Set up lender team
- [ ] Initialize lending pool
- [ ] Deploy on testnet
- [ ] Conduct security audit
- [ ] Test payment calculations

## License
MIT
