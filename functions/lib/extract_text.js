// Turns an uploaded file (its bytes, held in memory) into plain text.
// Nothing here touches Firebase, so it is easy to test on its own.

const mammoth = require('mammoth');
const { MIN_WORDS, countWords } = require('./build_prompt');

const MAX_FILE_BYTES = 4 * 1024 * 1024; // 4 MB: Vercel refuses requests over 4.5 MB
const MAX_PDF_PAGES = 150;

// An error whose message is safe, and friendly, to show the player.
class ExtractError extends Error {}

function detectType(bytes) {
  const starts = (text) => [...text].every((ch, i) => bytes[i] === ch.charCodeAt(0));
  if (starts('%PDF')) return 'pdf';
  if (starts('PK')) return 'docx'; // a .docx file is a zip archive
  if (bytes[0] === 0xd0 && bytes[1] === 0xcf) return 'olddoc'; // old Word .doc
  return 'text';
}

async function pdfToText(bytes) {
  // unpdf is an ES module, so it is loaded with import() from this CommonJS file.
  const { extractText, getDocumentProxy } = await import('unpdf');
  let pdf;
  try {
    pdf = await getDocumentProxy(bytes);
  } catch (e) {
    if (e?.name === 'PasswordException') {
      throw new ExtractError('This PDF is password-protected. Remove the password and try again.');
    }
    throw new ExtractError('We could not read this PDF.');
  }
  if (pdf.numPages > MAX_PDF_PAGES) {
    throw new ExtractError(`This PDF has too many pages (the limit is ${MAX_PDF_PAGES}).`);
  }
  try {
    const { text } = await extractText(pdf, { mergePages: true });
    return { text, pages: pdf.numPages };
  } catch (e) {
    throw new ExtractError('We could not read this PDF.');
  }
}

async function docxToText(bytes) {
  try {
    const result = await mammoth.extractRawText({ buffer: Buffer.from(bytes) });
    return result.value;
  } catch (e) {
    throw new ExtractError('We could not read this Word file. Make sure it is a .docx file.');
  }
}

function plainToText(bytes) {
  if (bytes.includes(0)) {
    throw new ExtractError('This file is not a text, PDF or Word file.');
  }
  try {
    return new TextDecoder('utf-8', { fatal: true }).decode(bytes);
  } catch (e) {
    throw new ExtractError('This text file is not saved as UTF-8. Save it as UTF-8 and try again.');
  }
}

// Remove junk characters and collapse long runs of blank lines.
function tidy(raw) {
  return String(raw)
    .replace(/\u0000/g, '')
    .replace(/\r\n?/g, '\n')
    // Line by line, not one big pattern: a pattern for "spaces before a line
    // end" takes minutes on a file that is mostly spaces.
    .split('\n').map((line) => line.trimEnd()).join('\n')
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}

// Input: the file's bytes. Output: { text, kind, pages, words }.
async function extractNotes(input) {
  // A plain copy: PDF.js dislikes Node's Buffer type.
  const bytes = new Uint8Array(input);
  if (bytes.length === 0) throw new ExtractError('This file is empty.');
  if (bytes.length > MAX_FILE_BYTES) {
    throw new ExtractError('This file is too large (the limit is 4 MB).');
  }

  const kind = detectType(bytes);
  let raw;
  let pages = null;
  if (kind === 'pdf') {
    ({ text: raw, pages } = await pdfToText(bytes));
  } else if (kind === 'docx') {
    raw = await docxToText(bytes);
  } else if (kind === 'olddoc') {
    throw new ExtractError('Old .doc files are not supported. Save it as .docx and try again.');
  } else {
    raw = plainToText(bytes);
  }

  const text = tidy(raw);
  const words = countWords(text);

  // Lots of pages but almost no words: pictures of text, not text.
  if (kind === 'pdf' && words < MIN_WORDS && words / pages < 20) {
    throw new ExtractError(
      'This PDF looks like a scan (pictures of pages), so there is no text to read. ' +
        'Please upload a text-based PDF, a Word file or a .txt file.',
    );
  }
  return { text, kind, pages, words };
}

module.exports = { ExtractError, MAX_FILE_BYTES, extractNotes };