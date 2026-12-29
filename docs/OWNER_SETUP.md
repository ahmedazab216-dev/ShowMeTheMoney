# Owner setup checklist

This workspace uses the dedicated Supabase project `vjzjhvvuyxfgrwbmhdwe`.

## First owner bootstrap

The database currently has zero Auth users and zero profile rows. Sign-in will remain unavailable until the first owner account is created.

1. In Supabase Dashboard → Authentication → Users, create/invite the intended owner account using the owner's email address. Do not put passwords or secret keys in this repository.
2. Copy the Auth user UUID from the dashboard.
3. In the SQL Editor, run the following statement after replacing the UUID and email with the exact owner account values:

```sql
insert into public.profiles (id, full_name, email, role, is_active)
select id, 'Workspace Owner', email, 'owner', true
from auth.users
where id = 'REPLACE-WITH-AUTH-USER-UUID'::uuid
on conflict (id) do update
set role = 'owner', is_active = true, email = excluded.email;
```

4. Confirm that exactly one matching profile exists and its role is `owner`. Never let a user self-assign a role from the client.
5. Set `.env.local` with `VITE_SUPABASE_URL` and the Supabase publishable key only.
6. Sign in and verify owner access. Test staff and viewer accounts separately against RLS.

## Roles

- `owner`: full workspace administration, including record deletion.
- `admin`: administrative access, including record deletion.
- `staff`: create and update business records.
- `viewer`: read-only access.

## Commission controls

The database prevents a commission from becoming due, invoiced, partially paid, or paid unless:
- commission terms belong to the same deal;
- buyer and supplier agreement flags are both true;
- a written agreement URL is recorded;
- the agreed trigger timestamp and evidence URL are recorded.

This app records commercial evidence. It does not send external messages, sign contracts, accept commercial terms, or make payments.

## Security

- Keep the service-role/secret key and database password out of frontend variables and GitHub.
- Use the publishable key in the browser; RLS remains the authorization boundary.
- Never place user exports, customer personal data, credentials, or private documents in the public repository.
- Review RLS and Supabase security issues before production deployment.
