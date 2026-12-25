/**
 * Display customizations.
 *
 * Thinking starts hidden through the `hideThinkingBlock` setting. Pi keeps the
 * reasoning in the transcript: click an individual label to expand it, or use
 * Ctrl+T to toggle all thinking blocks.
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const HIDDEN_THINKING_LABEL = "▸ Reasoning hidden (Ctrl+T or click to expand)";

export default function displayExtension(pi: ExtensionAPI) {
	pi.on("session_start", (_event, ctx) => {
		if (!ctx.hasUI) return;
		ctx.ui.setHiddenThinkingLabel(HIDDEN_THINKING_LABEL);
	});
}
