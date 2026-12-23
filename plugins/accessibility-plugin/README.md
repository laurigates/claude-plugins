# Accessibility Plugin

Skills for building accessible interfaces and the design tokens behind them.

## Skills

| Skill | Use it for |
|-------|------------|
| `accessibility-implementation` | WCAG 2.1/2.2 compliance, ARIA patterns (modals, tabs, forms, live regions), keyboard navigation, focus management, automated and manual accessibility testing |
| `design-tokens` | CSS custom property architecture (primitive, semantic, component), light/dark themes, Tailwind integration, token naming |

Both load automatically when the request matches. For example:

```
Make the registration form WCAG 2.1 AA compliant
Set up design tokens with a light and a dark theme
```

To add accessibility tests to a project (Playwright with axe-core), use `configure-plugin:configure-ux-testing`.

## Installation

```bash
claude plugin marketplace add laurigates/claude-plugins
claude plugin install accessibility-plugin@laurigates-claude-plugins
```

## References

- [WCAG quick reference](https://www.w3.org/WAI/WCAG22/quickref/)
- [ARIA Authoring Practices Guide](https://www.w3.org/WAI/ARIA/apg/)
- [axe-core](https://github.com/dequelabs/axe-core)
- [Design Tokens Format](https://www.designtokens.org/)
