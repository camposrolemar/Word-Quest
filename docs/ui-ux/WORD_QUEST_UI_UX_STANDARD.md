# WORD QUEST UI/UX STANDARD

This document defines the permanent UI/UX direction for **Word Quest: Secret Sentence Mission** (Godot 4.7.2, GL Compatibility, mobile-first educational game).

## 1. Visual Identity

- **Aesthetic:** Storybook-inspired Filipino village. Warm, welcoming, colorful, child-friendly.
- **World cues:** Wooden signs/planks, cream/parchment panels, rounded cards, friendly illustrations, foliage, and natural village elements.
- **Typography:** Fredoka for expressive headings/titles; Nunito for readable body/UI text. Large, high-contrast, child-readable sizing.
- **Color/feedback language:** Warm wood + cream base; green for primary/correct/progress; soft red/pink for incorrect/retry (supportive, never harsh); gold for stars/rewards.
- **Consistency:** Reuse the same panel, button, badge, progress, and feedback patterns across all activities. Do not introduce unrelated visual styles.

## 2. Target Audience

- **Learners:** Grade 3 (developing reading and motor control).
- **Design for:** Clear instructions, simple interactions, obvious next actions, supportive feedback.
- **Avoid:** Clutter, dense text, small controls, hidden primary actions, desktop-worksheet layouts, unnecessary scrolling.

## 3. Layout (Mobile-First)

- **Primary:** Mobile portrait. **Also support:** Landscape.
- **Required QA viewports:** 360x800, 390x844, 412x915, 600x800, 854x480, 1280x720.
- **Viewport rule:** Important actions (especially START/CONTINUE/NEXT/answer controls) must be visible within the viewport. No unnecessary scrolling.
- **Structure:** Use progressive disclosure. Show only information needed for the current stage (intro, question, follow/read, comprehension, completion).
- **Spacing:** Keep safe margins; avoid placing critical UI in outer edges; respect Android aspect ratios (16:9 to ~20:9).
- **Implementation:** Use anchors/containers/size flags (VBox/HBox/PanelContainer/HFlowContainer as appropriate), not hardcoded absolute positions for responsive UI.

## 4. Touch Interaction

- **Minimum touch target:** 48 logical pixels minimum; prefer 88x88 px at 1280x720 base for primary actions (per project AGENTS rule, 96-120 px ideal for key actions).
- **Spacing:** At least 16 px between adjacent tappable targets where practical.
- **States:** Every interactive control must have clear normal/pressed/disabled/selected/correct/incorrect/completed states.
- **Feedback:** Immediate, readable, supportive. Wrong answers encourage retry; correct answers confirm and advance only by the activity's rules.
- **Accessibility/motor:** Avoid tiny icon-only controls. Labels must remain readable and tappable.

## 5. Character Integration

- Use the **actual selected 3D Boy/Girl Player3D character** where appropriate (from `GameState`/existing village avatar configuration).
- Preserve character selection and existing player systems.
- Do not replace the 3D character with unrelated static illustrations unless explicitly requested.
- Character presentation must not obscure learning content or primary controls.

## 6. Activity Screen Structure

Every activity should follow a consistent structure (adapted per phase):

1. **Header:** Activity/location identity + title + back/home navigation + compact progress/score/stars when useful.
2. **Instruction area:** Short, clear, age-appropriate instruction for the current phase only.
3. **Main learning area:** The sentence/word/choice interaction is the visual focus.
4. **Primary action:** Obvious CTA (START, LISTEN, REPLAY, NEXT, FINISH) visible in-viewport.
5. **Feedback:** Clear correct/incorrect/support message near the interaction.
6. **Completion:** Result summary, stars/score/mastery as defined by activity, replay/back actions.

## 7. Content & UX Rules

- Keep instructions short; prefer 1-3 steps on intro.
- Do not show future-phase controls before they are needed.
- Keep target words/sentences readable at all required sizes.
- Preserve gameplay logic and learning content unless explicitly authorized.
- For UI changes, prefer reusable components/patterns over one-off scene-only hacks.
