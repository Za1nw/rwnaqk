# google-play-app-auditor

Codex skill for evidence-based Google Play application-code audits, one requirement at a time.

## Install in a project

1. Extract the folder `google-play-app-auditor` into your repository's `.agents/skills/` directory.
2. The final path should be:
   `.agents/skills/google-play-app-auditor/SKILL.md`
3. Restart/reload Codex if it does not discover the skill automatically.
4. In Codex, invoke it by asking:
   `Use the google-play-app-auditor skill. Start with requirement 01 only. Read-only assessment; do not edit files.`

## Global installation

You may instead place the folder under your Codex user skills directory if that is how your Codex installation is configured. Project-level installation is recommended so the skill is versioned with the repository.

## Safety model

The skill is read-only until the user explicitly approves a requirement-specific repair plan. It does not perform Play Console account administration or publishing.
