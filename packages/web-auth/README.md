# Shared browser authentication

Account transport and the account client do not select a school or platform profile. The transport also admits the two explicit Account-authenticated invitation claim actions, without school access tokens. Both applications compose them with the generated API client. Access tokens are held in memory, pinned to a canonical API origin, renewed once per origin and cleared when authentication changes. Mutating requests are never automatically replayed after a rejected token.

Application admission, routing, local UI state and business permissions remain owned by each application. The school app retains compatibility re-exports for existing imports and tests.

The `@edaya/web-auth/testing` entry shares transient OTP capture state between the school and admin apps. Each app provides its reactive state, Account request port and callbacks. Only the build-gated testing components import it; the package does not submit or verify codes.
