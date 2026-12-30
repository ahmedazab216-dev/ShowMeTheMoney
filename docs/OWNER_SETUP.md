# Aytoman Global owner and organization setup

The workspace uses the dedicated Supabase project `vjzjhvvuyxfgrwbmhdwe`.

## Current owner bootstrap

The initial owner account and profile already exist in the current Supabase project. Do not create a second owner or repeat the bootstrap procedure in the live project.

The organization-tenancy migration creates the initial **Aytoman Global** organization, enrolls existing active profiles, and assigns the existing owner to it. Existing trade, partnership and Aqiqah records are retained and assigned to that initial organization.

## Adding team members

1. Create or invite the person in Supabase Authentication.
2. Confirm that the Auth user has a matching `public.profiles` row. New profiles do not receive organization access automatically.
3. In Aytoman Global, open **Organization members** and add the existing profile UUID with the appropriate organization role.
4. Activate the membership only after the person is approved for access.
5. Test the new account with the intended role.

Organization roles:
- `owner`: full administration of the active organization, including record deletion and membership management.
- `admin`: organization administration, including record deletion and membership management.
- `staff`: create and update business records; no deletion.
- `viewer`: read-only access.

The global `profiles.role` is reserved for platform-level administration. Tenant permissions are stored in `organization_memberships`; users cannot self-assign either role.

## Organizations and data isolation

- The platform owner can create organizations from the **Organizations** workspace.
- The creator is automatically enrolled as an organization owner.
- Users with more than one active membership can switch organizations from the workspace header.
- Every tenant-owned record receives the active organization ID automatically.
- RLS restricts business records to the active organization. Cross-organization references and attempts to move records between organizations are rejected by database triggers.
- Profile details are visible only to the signed-in user and members of the same active organization.
- Removing or suspending membership revokes access. Suspended organizations cannot be selected.

Do not disable RLS or manually remove organization IDs from records. Any cross-organization data transfer must use a separately reviewed, audited migration.

## Commission controls

The database prevents a commission from becoming due, invoiced, partially paid, or paid unless:
- commission terms belong to the same deal and organization;
- buyer and supplier agreement flags are both true;
- a written agreement reference is recorded;
- the agreed trigger timestamp and evidence reference are recorded.

This app records commercial evidence. It does not send external messages, sign contracts, accept commercial terms, or make payments.

## Official platform integration

A platform or institution may be listed and have outreach history without being an official integration. The integration status can become approved only when the approval reference and approval date are recorded. A connected state additionally requires the documented integration method. Never label an integration official based only on an application being accepted or a contact replying.

## Security

- Keep service-role/secret keys and database passwords out of frontend variables and GitHub.
- Use the Supabase publishable key in the browser; RLS remains the authorization boundary.
- Never place user exports, customer personal data, credentials, or private documents in the public repository.
- Run the tenant-isolation, role, commission, and official-integration tests before production deployment.
