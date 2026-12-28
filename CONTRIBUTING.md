# Contributing

The following guidelines describe how to submit questions, report issues, and contribute changes to this repository.


## Proposing New Features or Fixing Issues

If you encounter an issue, have a question or want to suggest an enhancement to SyncWeave, you are welcome to submit a [request](https://github.com/ibm-verify/SyncWeave/issues) before you implement.
Before submitting, please search for similar issues, as someone may have reported the same one already.


## Local Environment Setup and Build Instructions

Forllow the [Local Environment And Build Instructions](docs/syncweave_local_env_and_build_steps.md) to setup envrionment and local build.

## Create a GitHub Account

Follow GitHub's official sign-up guide: [Creating an account on GitHub](https://docs.github.com/en/account-and-profile/how-tos/account-management/creating-an-account-on-github)

## Pull Requests

To contribute to the repository, follow these steps:

1. Fork the repository
2. Develop and test your code changes:
    * Add one or more tests to validate your changes.
    Forllow the [Sanity and Unit test Guide](docs/syncweave_sanity_unit_tests.md) to understand more about test suite.
3. Ensure that all builds and tests pass without errors.
4. Commit your changes. Add a descriptive prefix to commits. The list allowed is as below:
   - `feat` for features
   - `fix` for bug fixes
   - `revert` for reversing a change
   - `docs` for documentation and examples
   - `style` for formatting and other related changes
   - `refactor` is self-explanatory
   - `test` for test case changes
   - `build` for build changes
   - `autogen` for any auto-generated code or documentation
   - `security` for any security fixes and enhancements
   - `ci` for changes to continuous integration
   - `chore` is self-explanatory
5. Push to your fork and submit a pull request to the `main` branch. Include the tests executed in the pull request.

### License header in source files

Each source file must include a license header for the Apache Software License 2.0. Using the SPDX format is the simplest approach.
e.g.
```
/*
Copyright contributors to the SyncWeave project

SPDX-License-Identifier: Apache-2.0
*/
```

### Sign your work

In accordance to the approach used by the Linux® Kernel [community](https://elinux.org/Developer_Certificate_Of_Origin) and described in the [Developer's Certificate of Origin 1.1 (DCO)](https://github.com/hyperledger/fabric/blob/master/docs/source/DCO1.1.txt), we request that each contributor signs off their change by adding a `Signed-off-by` line to each commit message.

Here is an example Signed-off-by line, which indicates that the submitter accepts the DCO:

```
Signed-off-by: John Doe <john.doe@example.com>
```

You can include this automatically when you commit a change to your
local git repository using the following command:

```
git commit -s
```
## Pull Request Best Practices

A well-written pull request gets reviewed faster and merged sooner. Use the checklist below.

### Before Opening a PR

- [ ] I have read [`CONTRIBUTING.md`](https://github.com/ibm-verify/vdi-syncweave/blob/main/CONTRIBUTING.md) and followed its guidelines.
- [ ] I have read the [Apache License 2.0](https://github.com/ibm-verify/vdi-syncweave/blob/main/LICENSE) and accept its terms.
- [ ] I have read the [Developer's Certificate of Origin 1.1 (DCO)](https://github.com/hyperledger/fabric/blob/master/docs/source/DCO1.1.txt) and accept its terms.
- [ ] My branch is up to date with `upstream/main`.
- [ ] All existing tests pass locally.
- [ ] I have added tests for any new behaviour.
- [ ] Every commit includes a `Signed-off-by` line (`git commit -s`).
- [ ] Every new or modified source file includes the SPDX Apache-2.0 license header.
- [ ] My commit message prefix matches one of the types in `CONTRIBUTING.md`.

### Writing a Good PR Description

A good description answers:

1. **What does this PR do?** — A short summary.
2. **Why is this change needed?** — Link the relevant issue (`Closes #42`).
3. **How was it tested?** — Describe what you ran and what the result was.
4. **Screenshots** (if applicable) — Before/after screenshots for UI changes.

### Responding to Review Feedback

- Maintainers may request changes. This is normal and expected — it is how open source improves code.
- Push follow-up commits to the **same branch**; the pull request updates automatically.
- Respond to every review comment, either with a code change or an explanation of why you disagree (politely).
- Do not force-push unless a maintainer explicitly asks for it.

## Code review process

Once your pull request is submitted, a Project maintainer should be assigned to review your changes.

The code review should cover:

Contributors are expected to respond to feedback from reviewers in a constructive manner.
Reviewers are expected to respond to new submissions in a timely fashion, with clear language if changes are requested.

Once the pull request is approved, the maintainer will decide the schedule to merge.

## Additional Resources

* [General GitHub documentation](https://help.github.com/)
* [GitHub pull request documentation](https://help.github.com/send-pull-requests/)