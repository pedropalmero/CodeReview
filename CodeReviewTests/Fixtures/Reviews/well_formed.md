### Summary
This change adds a new authentication middleware that validates JWT tokens.
It follows the existing pattern but introduces a subtle timing issue near line 42.

### Strengths
- Clean separation of concerns with the middleware approach
- Comprehensive error types for different failure modes
- Good use of async/await

### Issues

#### Issue 1: Timing vulnerability
**File**: src/auth/middleware.ts:42
**Severity**: high
The JWT expiration check uses `Date()` at validation time but the token was created earlier. Under clock skew, tokens may be accepted after expiry.

#### Issue 2: Missing input validation
**File**: src/auth/validate.ts:15
**Severity**: medium
The `userId` field is not validated for format before being passed to the database query.

### Recommendations
- Add a clock skew tolerance parameter to the JWT validation
- Validate all user input fields before database operations
