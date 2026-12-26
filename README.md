# AWS re/Start dispatch action

This public composite action dispatches the KC and/or lab workflows in an
operator-controlled backend repository. It contains **no KC answers or lab
implementation**. Backend student credentials remain GitHub Actions secrets in
the backend repository, never workflow inputs.

## Trainer setup

1. Install the `example-trainer.yml` workflow in the trainer's repository.
2. Set repository secret `AWS_RESTART_DISPATCH_TOKEN` to a fine-grained token
   scoped to the backend repository with **Actions: write** and no Contents
   access. The operator must issue or approve that token for the backend.
3. Open the trainer repository's Actions tab and run **Run AWS re/Start learner**
   with a backend account ID. Use `agree_terms=true` only after the learner
   authorizes accepting Vocareum Terms of Use.

The action returns backend KC and lab run URLs when GitHub's dispatch API
provides them. Trainer repositories do not checkout or execute backend code.
The backend must be private to prevent source browsing; a composite action that
executes the backend scripts in the trainer's own runner would expose them.
