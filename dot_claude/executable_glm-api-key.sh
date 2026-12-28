#!/bin/sh
# Print the auth token for Claude Code's apiKeyHelper.
# Claude Code reads ~/.claude/settings.json directly (including from Orca's
# structured chats), so the GLM Coding Plan key is loaded here instead of
# being written into settings.json.
if [ -n "${ANTHROPIC_AUTH_TOKEN:-}" ]; then
    printf '%s\n' "$ANTHROPIC_AUTH_TOKEN"
    exit 0
fi
if [ -n "${ANTHROPIC_API_KEY:-}" ]; then
    printf '%s\n' "$ANTHROPIC_API_KEY"
    exit 0
fi
if [ -n "${ZAI_CODING_CN_API_KEY:-}" ]; then
    printf '%s\n' "$ZAI_CODING_CN_API_KEY"
    exit 0
fi
key_file="$HOME/.config/secrets/api-keys.env"
if [ -r "$key_file" ]; then
    key=$(sed -n 's/^[[:space:]]*export[[:space:]]*ZAI_CODING_CN_API_KEY=//p' "$key_file" | head -n 1 | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//")
    if [ -n "$key" ]; then
        printf '%s\n' "$key"
        exit 0
    fi
fi
if command -v op >/dev/null 2>&1; then
    op item get glm-anthropic-api-key --fields password --reveal 2>/dev/null && exit 0
fi
exit 1
