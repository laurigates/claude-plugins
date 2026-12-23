/** The Foundry module id — must match module.json `id`, the install folder, and
 * the release zip name. Derived from a single source so it can never drift. */
export const MODULE_ID = '{{ module_id }}';

/** Human-readable title, used as a console log prefix. */
export const MODULE_TITLE = {% if display_name contains "'" %}"{{ display_name }}"{% else %}'{{ display_name }}'{% endif %};
