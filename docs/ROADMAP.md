# DarBikhir roadmap

Work through the tasks in order and tick each box in the same commit as the work.

- **[YOU]**: only the developer can do it. Stop, explain what is needed, and wait.
- **DECIDE**: ask the developer before starting. The recommended option comes first.
- BF / BNF numbers refer to the requirements in the academic report.

| Milestone | Planned dates | State |
|---|---|---|
| J1 Authentication | 21 Dec – 3 Jan | Done, tagged `v0.1-j1` |
| J2 Listings, search, favorites | 4 – 17 Jan | Done, tagged `v0.2-j2` |
| J3 Community and moderation | 18 – 31 Jan | Done, tagged `v0.3-j3` |
| J4 Messages, offers, visits, notifications | 1 – 14 Feb | Done, tagged `v0.4-j4` |
| J5 Semsar verification and CRM | 15 – 28 Feb | Built, waiting for the approval of the pull request and the developer's own test |
| J6 DarAI, staging, demo | 1 – 14 Mar | Features done, tagged `v1.0-mvp`; staging and the open boxes of section 4 remain |

## Closing a milestone

Every milestone ends with these steps. Replace `jX`, `<branch>` and the version.

- Run all the checks: `.\mvnw.cmd test`, `flutter analyze`, `flutter test`.
- Update `README.md`, `docs/design/jX-*.md` and `docs/report/table-1.4-schedule-tracker.md` (real dates, and variance = actual minus planned working days).
- Write the French text of the milestone for the report in `docs/report/jX-realisation.tex`: what was built, the choices made, the tests.
- Commit and push the branch, then wait for a green CI: `gh run watch` if the GitHub CLI is installed, otherwise ask the developer to check the Actions tab.
- **[YOU]** Try the milestone in the running app and take the screenshots for the report.
- Get the pull request approved by the other person, and answer every comment.
- Merge and tag from the command line, not with the merge button of GitHub:

```powershell
git push origin <branch>:develop <branch>:main
git tag -a v0.X-jX -m "Milestone JX"
git push origin v0.X-jX
```

---

## 0. Finish J2 (branch `feat/j2-listings`)

All checks passed on 27 December: 60 backend tests, 24 Flutter tests, no analyzer issue.

- [x] Run all the checks and fix what fails.
- [x] Commit in four parts, then push with `git push -u origin feat/j2-listings`:
  - [x] `feat(j2): add listings API with search, photos and favorites`: `Darbikhir/`, `docker-compose.yml`, `.env.example`
  - [x] `feat(j2): add listing screens, favorites and owner space`: `DarBikhir-front/`, including `pubspec.lock`
  - [x] `docs(j2): describe listing rules and endpoints`: `README.md`, `docs/design/`, `docs/report/`
  - [x] `chore: add Claude Code instructions and roadmap`: `CLAUDE.md`, `docs/ROADMAP.md`
- [x] Add a `.gitattributes` with `* text=auto` (Windows scripts `*.cmd text eol=crlf`, `mvnw text eol=lf`), because the files mix two line-ending styles. Commit it alone, together with the renormalized files: `chore: normalize line endings`.
- [x] Remove the peer-review line from `.github/PULL_REQUEST_TEMPLATE.md`. (Pull requests were not used from J2 to J4; they are back since J5.)
- [x] **[YOU]** Try the full path: become an owner, create a listing, add a photo taken with a phone, publish it, find it as a visitor, add it to favorites, archive it.
- [x] Close the milestone: tag `v0.2-j2`.

## 1. J3: DarCommunity and moderation (BF05, BF06, BNF12)

Branch `feat/j3-community`, from `main`.

- [x] **DECIDE** Who creates communities: a fixed list by city and theme, created by a migration (chosen on 27 December).
- [x] Write `docs/design/j3-community.md`: rules, states, endpoints, screens.
- [x] Migration: communities, posts, comments (one level of replies), votes, reports. One vote per member and target, enforced by a unique constraint.
- [x] API: read communities, posts and comments without an account; write, edit and delete one's own content; vote up, down or cancel; sort by newest or score; paging.
- [x] Reports (BF06): a member reports a post, a comment or a **listing**, with a reason. One open report per member and target. Nobody reports their own content.
- [x] Moderation for ADMIN: queue of open reports, then dismiss or hide the content, with a written reason. Hidden content disappears for everyone except its author, who sees that it was hidden. Every decision is audited.
- [x] A hidden listing leaves the search and the favorites, and its owner cannot publish it again.
- [x] Hide a post automatically after 50 open reports, until an administrator decides, and let administrators restore hidden content (added on 27 December).
- [x] Limit how often one member can post, comment and report, to stop spam.
- [x] Flutter: community list, posts, post detail with comments and votes, editor, report dialog (also on the listing detail), moderation screen for admins. Add the tab to `AppShell`; keep at most five tabs.
- [x] Tests: double votes, votes from two devices at once, editing someone else's post, hidden content, reports by a suspended account.
- [x] Commits: migration and API, reports and moderation, Flutter screens, docs. Push after each one.
- [x] **[YOU]** Try the full path: publish, comment, vote, report, then hide the content as an administrator. Take the screenshots.
- [x] **[YOU]** Try the automatic hiding and the restoring, with `REPORTS_BEFORE_HIDING` set to 1.
- [x] Close the milestone: tag `v0.3-j3`.

## 2. J4: DarDeal (BF07, BF08, BF09, BF14, BNF02)

Branch `feat/j4-deal`, from `main`. This is the most delicate milestone: do it in this order and push after each part.

- [x] **DECIDE** How new messages arrive: refresh every few seconds (chosen on 27 December).
- [x] **DECIDE** Notifications: inside the app only (chosen on 27 December).
- [x] Write `docs/design/j4-deal.md`, with the state diagram of an offer from section 3.3.1 of the report.
- [x] **Conversations**: one per listing and seeker. Only the two participants can read them; anyone else gets `404`, admins included. Nobody writes to themselves. Archiving a listing keeps its conversations readable.
- [x] **Blocking a contact**: no new message, offer or visit in either direction; the history stays readable.
- [x] **Offers**: PENDING, ACCEPTED, REFUSED, COUNTERED, EXPIRED, CANCELLED. A counter-offer creates a new offer linked to the previous one; nothing is overwritten. Only the receiver answers. At most one PENDING offer per conversation.
- [x] Protect answers with a version number (`@Version`): when two answers arrive together, one wins and the other gets `409`. Test it with real threads, as in `AccountSecurityIntegrationTests`.
- [x] Offers expire: an expired offer can never be accepted, even if no scheduled job has run yet.
- [x] **Visits**: propose a date, confirm, cancel. No date in the past.
- [x] **Notifications**: new message, offer, answer, visit, moderation decision. List, unread count, mark as read. The text never contains the content of a message.
- [x] Show clearly that accepting an offer is not signing a lease (required by the report).
- [x] Flutter: "Contacter" on the listing detail, conversation list, chat with offers and visits inside the thread, notification screen with a badge.
- [x] Close the milestone: tag `v0.4-j4`.

## 3. J5: DarPro (BF10, BF11, BF12, BNF02)

Branch `feat/j5-pro`, from `main`.

- [x] **DECIDE** Which documents a semsar must provide, and how long they are kept after the decision: identity card and one professional proof, deleted 30 days after the decision (chosen on 27 December). Still to do by the developer: identity documents are personal data, so ask the supervisor about Moroccan Law 09-08.
- [x] Write `docs/design/j5-pro.md`.
- [x] Professional profile: activity zone, presentation, public page with the badge.
- [x] Private documents: PDF, JPEG or PNG, content checked, stored in a folder separate from the photos, never served by a public URL. Only the applicant and admins can read them, and each reading by an admin is audited.
- [x] Verification: submit, approve or refuse with a mandatory reason, submit again after a refusal. Approval grants SEMSAR through `user_granted_roles`; an admin can withdraw it. The badge says what was checked and is not a guarantee.
- [x] Mini-CRM: prospects with the stages NEW, CONTACTED, VISIT, NEGOTIATION, WON, LOST, notes, and an optional link to a listing or a conversation. Each semsar sees only their own prospects.
- [x] Small dashboard: number of prospects per stage, published listings.
- [x] Notify the semsar of the decision, with the J4 notifications.
- [x] Flutter: application form with its status, review screen for admins, CRM board, public professional page.
- [x] Tests: another semsar's prospects and documents answer `404`; approval and refusal at the same time; no document reachable without a token.
- [ ] Close the milestone: tag `v0.5-j5`.

## 4. J6: DarAI, validation, staging, demo (BF13, BNF03, BNF08, BNF10, BNF11)

Branch `feat/j6-ai-staging`, from `main`.

**DarAI**

- [x] **DECIDE** Provider: the local model of the chatbot below, with the rules as fallback (31 December). The settings of an external provider were removed.
- [x] ~~`POST /api/v1/ai/search`~~ (merged into the chat on `feat/darai`) for signed-in members: a sentence in French, darija or English becomes the criteria of `ListingSearchRequest`, which are validated and then run by the existing J2 search. The model never sees the database and never writes a listing.
- [x] Return the criteria that were understood, so the user can correct them. If the model fails, is slow, or answers nonsense, use the rules.
- [x] Limit the number of requests per member, set a timeout, and do not log the sentences.
- [x] Treat the sentence as data: "ignore your instructions" must change nothing. Test it.
- [x] Flutter: DarAI screen with the understood criteria as chips and the results as listing cards.

**Map** (branch `feat/explore-map`, on top of J6; rules in `docs/design/explore-map.md`)

- [x] Approximate positions of the listings, search in an area, closest offers around it.
- [x] Map as the first screen after signing in, with the search sheet, DarAI, offers, visits and messages.
- [x] Place of a listing chosen on the map by its owner, required, and kept to about 100 m.
- [x] Route to an offer or a zone, by car or on foot.
- [x] Search of any real place (OpenStreetMap, branch `feat/map-search`), its pin, an adjustable radius, "Rechercher dans cette zone", a lighter map and a side panel on a computer.
- [ ] **[YOU]** Try it in a browser and on a phone, after the tests of J5 and DarAI on their own branches.
- [ ] **DECIDE** Map images for the public version: the free OpenStreetMap server only accepts light use, and the dark CARTO images now need a key. The free route server (`routing.openstreetmap.de`) and the free place server (`photon.komoot.io`) have the same limit.

**Communities** (branch `feat/communities`, on top of the map; rules in `docs/design/communities.md`)

- [x] Communities by city, district and topic, with rules, members and creation by a member.
- [x] Posts with photos, link, tag and attached listing; replies on several levels; saved posts, search, profiles with karma, blocked members, reply notifications.
- [x] Moderators of each community: reports, removals, pinned and closed posts, bans.
- [ ] **[YOU]** Try it with two accounts, on the phone or in the browser.

**Chatbot** (branch `feat/chatbot`, on top of the communities; rules in `docs/design/chatbot.md`)

- [x] **DECIDE** Provider: a local model with Ollama, `qwen3.5:4b`, free and private (chosen on 29 December).
- [x] Backend: tools on the existing services with the rights of the member, streamed answers, limits, memory of the search, confirmations.
- [x] Flutter: button on the main screens, listing cards, exact selection on the map, suggested questions, new conversation.
- [ ] **[YOU]** Try the six scenarios of `docs/design/chatbot.md` on the phone or in the browser.
- [ ] **DECIDE** Model of the public version: a server with a graphics card for Ollama, or a paid API (cost and Moroccan Law 09-08 check first).

**One DarAI and the navigation** (branch `feat/darai`, on top of the chatbot)

- [x] One screen, one conversation, one service and one name; the sentence reader of J6 answers when the model is off.
- [x] Actions from the chat, each one approved on a card.
- [x] Answers in real darija, with suggestions that always give a result.
- [x] One floating navigation bar on every screen.
- [x] "Créer une communauté" in the drawer and in the menus.

**Security and quality**

- [ ] CI: add a static analysis tool (Semgrep or CodeQL), a Trivy scan of the Docker image, and Dependabot.
- [ ] Prepare a Keycloak realm for staging: `directAccessGrantsEnabled` off for `darbikhir-mobile`, exact `webOrigins` and redirect addresses instead of `*`, `verifyEmail` on, a real mail server.
- [x] Keycloak in production mode on PostgreSQL instead of `dev-file`, without the old hostname settings; accounts moved with `scripts/keycloak-to-postgres.ps1` (branch `fix/keycloak-reliability`).
- [x] Sign-in that survives an outage of Keycloak: public keys kept by the backend, retries and automatic return in the app, one message per cause, `start.cmd` with the phone tunnel.
- [ ] Android: sign the release with a real key kept outside the repository; it uses the debug key today.
- [ ] Measure the search with about 10,000 listings and note the result; the target is p95 under 2 s.
- [ ] Back up PostgreSQL and the photos, restore them on an empty environment, and write down the steps.

**Staging and demo**

- [ ] **DECIDE** Where to deploy, and the domain name. Ask for the budget first.
- [ ] Deploy with HTTPS, then run an OWASP ZAP baseline scan and fix the important findings.
- [ ] Script that fills an empty environment with fictional demo data. It must refuse to run in production.
- [ ] `docs/demo.md`: a 10-minute scenario, from the search to an accepted offer, including a commit blocked by the pipeline.
- [x] Tag `v1.0-mvp` (asked by the developer on 1 January 2027, before staging and the last security tasks).

---

## Report (Overleaf)

- [ ] **[YOU]** Paste the 8 blocks of `docs/report/corrections-rapport.tex`. Block 7 says the backend has 32 tests, which was true at the end of J1.
- [ ] **[YOU]** Confirm with the supervisor who the authors of the report are and how the work was shared (one developer from J2 to J4, two people since J5), then update the authors and `table-1.4-schedule-tracker.md`.
- [ ] At the end of each milestone, add its `docs/report/jX-realisation.tex` to chapter 4.

## Not in the MVP

Subscriptions, commissions, rent and lease management, DarPassport, advanced AI (BF15 to BF18, V2) and DarServices (BF19, V3). Do not start them.
