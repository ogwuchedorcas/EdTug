// Usage: node functions/test_extract.js "path\to\file" ["save_text_to.txt"]
// Put the path in "double quotes" if it contains spaces.
const fs = require('fs');
const { extractNotes, ExtractError } = require('./lib/extract_text');

const [file, saveTo] = process.argv.slice(2);
if (!file) {
  console.error('Usage: node functions/test_extract.js "path\\to\\file" ["save_text_to.txt"]');
  process.exit(1);
}

// Share of characters that are not letters, digits, spaces or common punctuation.
// Clean text should score near 0. Bullets and maths symbols count too, so
// treat this as a rough measurement, not a verdict.
function oddRatio(text) {
  const odd = text.match(/[^\p{L}\p{N}\s.,;:!?'"‘’“”•…()\[\]–—\/%+=<>&@#*_-]/gu) ?? [];  return odd.length / Math.max(1, text.length);
}

(async () => {
  let bytes;
  try {
    bytes = fs.readFileSync(file);
  } catch (e) {
    console.log(`Could not open the file (${e.code}). Check the path, and use "quotes" if it has spaces.`);
    process.exit(1);
  }

  try {
    const { text, kind, pages, words } = await extractNotes(bytes);
    console.log(`OK: ${kind}, pages ${pages ?? '-'}, ${words} words`);
    console.log(`odd-character score: ${(oddRatio(text) * 100).toFixed(2)}%`);
    if (saveTo) {
      fs.writeFileSync(saveTo, text, 'utf8');
      console.log(`text saved to ${saveTo}`);
    }
    console.log('--- first 300 characters ---');
    console.log(text.slice(0, 300));
  } catch (e) {
    if (e instanceof ExtractError) console.log('Friendly error shown to user:', e.message);
    else console.log('!! UNEXPECTED error in our extractor:', e);
  }
})();