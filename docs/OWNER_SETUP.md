# Owner setup checklist

1. In Supabase Authentication, create the owner user account.
2. Retrieve the Auth UUID from the user details.
3. Using the trusted project owner/admin SQL workflow, update the matching `public.profiles` row to role `owner`. Never let a user self-assign the owner role from the client.
4. Set `.env.local` with the project URL and publishable key only.
5. Sign in and verify owner access. Test staff and viewer accounts separately against RLS.
6. Verify commission transitions are blocked until written approvals, agreed terms, trigger date and evidence URL exist.

Never place database passwords, service-role keys or Supabase secret keys in this repository.
