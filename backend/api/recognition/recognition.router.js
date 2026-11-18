const router = require('express').Router();
const multer = require('multer');
const { success, failure } = require('../common/response');
const inference = require('./inference');
const { issue } = require('./receipt');
const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 8*1024*1024, files: 1, fields: 0 } });
let active = null;
function release(req) { if (active === req.recognitionRequest) active = null; }
const attempts = new Map();
router.use(require('../auth/token_validation').checkToken);
router.post('/', (req,res,next) => {
  const now = Date.now();
  for (const [key, value] of attempts) if (value.until < now) attempts.delete(key);
  const key = String(req.user.id), value = attempts.get(key) || { count: 0, until: now+60000 };
  if (++value.count > 10) return failure(res,429,'Please wait a minute before analysing more photos');
  attempts.set(key,value);
  if (active) return failure(res,429,'Recognition is busy; please try again shortly');
  req.recognitionRequest = Symbol('recognition-request');
  active = req.recognitionRequest;
  res.on('finish', () => release(req));
  res.on('close', () => { if (!req.file) release(req); });
  next();
}, upload.single('image'), async (req,res) => {
  try {
  if (!req.file) return failure(res,400,'Choose a photo');
  let image;
  const buf = req.file.buffer;
  const isJpeg = buf.length >= 3 && buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff;
  const isPng = buf.length >= 4 && buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4e && buf[3] === 0x47;
  const isWebp = buf.length >= 12 && buf.toString('ascii', 0, 4) === 'RIFF' && buf.toString('ascii', 8, 12) === 'WEBP';
  try {
    const sharp = require('sharp');
    const meta = await sharp(buf, { limitInputPixels: 25000000 }).metadata();
    if (!['jpeg','png','webp'].includes(meta.format)) return failure(res,400,'Choose a JPEG, PNG or WebP photo');
    image = buf;
  } catch (err) {
    // Fallback to magic-byte validation if sharp runtime requires newer Node.js
    if (String(err?.message || '').includes('sharp')) {
      if (!isJpeg && !isPng && !isWebp) return failure(res,400,'Choose a JPEG, PNG or WebP photo');
      image = buf;
    } else {
      return failure(res,400,'This image could not be read; choose a smaller valid photo');
    }
  }
  try {
    const result = await inference.recognize(image);
    result.image_sha256 = require('node:crypto').createHash('sha256').update(image).digest('hex');
    result.analysed_at = new Date().toISOString();
    const { probabilities, ...receiptResult } = result;
    return success(res, { ...result, recognition_token: issue(receiptResult, req.user.id) });
  } catch (error) {
    console.error('Recognition unavailable:', error.message, error.stack);
    return res.status(503).json({
      success: false,
      responseStatusCode: 503,
      errorCode: 'PA0006',
      message: 'Breed recognition is unavailable. You can still choose the animal and breed manually.',
      details: error.message
    });
  }
  } finally { release(req); }
});
router.use((error,req,res,next) => {
  release(req);
  if (error instanceof multer.MulterError) return failure(res,400,error.code === 'LIMIT_FILE_SIZE' ? 'Choose a photo smaller than 8 MB' : 'Upload one photo without extra fields');
  next(error);
});
module.exports = router;
