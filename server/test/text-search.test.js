import { test } from "node:test"
import assert from "node:assert/strict"
import { textMatches } from "../src/lib/common.js"

test("search keywords match Darija, MSA and French service names", () => {
  assert.ok(textMatches("علاج تساقط الشعر", "طيحان الشعر"))
  assert.ok(textMatches("Lissage brésilien", "ليساج"))
  assert.ok(textMatches("مساج بالزيوت العطرية", "ماساج بالزيوت"))
  assert.ok(textMatches("الحمام المغربي التقليدي", "حمام بلدي"))
  assert.ok(textMatches("تنظيف البشرة", "سوان الوجه"))
  assert.ok(textMatches("تحديد الشارب", "الشلاغم"))
  assert.ok(!textMatches("قص الشعر", "ليساج"))
})
