# Browser extension plan

The app is ready for a future extension that fills job forms. The extension itself is not built yet.

**What exists today**

- Every piece of profile data has a stable path, such as `personal.email` or `experience.company` (`ProfilePath`).
- `ATSMapping` links the fields of each form to those paths. Users can edit the links.
- "Copy as JSON" on the Job forms tab gives each form field with its path, value and whether it is required.

**What the extension will do**

1. Recognize the fields on a job page and match them to an `ATSMapping`.
2. Show every value before filling it, and let the user change it.
3. Fill the form. The user always presses the site's own submit button; the extension never does.
