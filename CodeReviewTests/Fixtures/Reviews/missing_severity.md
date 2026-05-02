### Summary
A small refactoring of the user service to remove duplication.

### Strengths
- Reduces code duplication across the codebase

### Issues

#### Issue 1: Potential null reference
**File**: src/user/service.ts:88
The user object may be null when accessed here without a prior null check.

### Recommendations
- Add null checks before accessing user properties
