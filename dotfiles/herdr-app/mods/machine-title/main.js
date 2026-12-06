import { View, div } from "gpui-kit";
import { setWindowTitle, spaces, theme } from "herdr";

export default class MachineTitle extends View {
  render() {
    const space = spaces().find((s) => s.active);
    const title = space ? `${space.machine ?? "local"}: ${space.name}` : null;
    if (title !== this.title) {
      this.title = title;
      setWindowTitle(title);
    }
    return div().size_full().bg(theme().chrome);
  }

  // Leaving this layout: don't leave an old machine name behind.
  async close() {
    setWindowTitle(null);
  }
}
