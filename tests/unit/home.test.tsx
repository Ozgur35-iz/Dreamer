import { renderToStaticMarkup } from "react-dom/server";
import { expect, test } from "vitest";
import Home from "../../src/app/page";

test("the homepage introduces guided practice", () => {
  const markup = renderToStaticMarkup(<Home />);

  expect(markup).toContain("Learn a hobby at your own pace");
});
