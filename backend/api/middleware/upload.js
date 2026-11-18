const multer = require("multer");
const path = require("path");

// Set up storage engine
const storage = multer.diskStorage({
    destination: (req, file, cb) => {
        const directory = path.join(__dirname, '../../uploads');
        require('fs').mkdirSync(directory, { recursive: true });
        cb(null, directory);
    },
    filename: (req, file, cb) => {
        const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
        cb(null, uniqueSuffix + path.extname(file.originalname)); // e.g., 168263.jpg
    }
});

const upload = multer({
    storage,
    limits: { fileSize: 10 * 1024 * 1024 },
    fileFilter: (req, file, cb) => {
        if (!/\.(png|jpe?g|webp|gif)$/i.test(file.originalname)) {
            const error = new Error('Upload a PNG, JPEG, WebP or GIF image');
            error.status = 400;
            return cb(error);
        }
        cb(null, true);
    }
});

function validated(handler) {
  return (req,res,next) => handler(req,res,async error => {
    if (error) return next(error);
    const files = req.file ? [req.file] : Object.values(req.files || {}).flat();
    try {
      for (const file of files) {
        const handle = await require('fs').promises.open(file.path,'r');
        const bytes = Buffer.alloc(12);
        try { await handle.read(bytes,0,12,0); } finally { await handle.close(); }
        const ext = path.extname(file.originalname).toLowerCase();
        const valid = ext === '.png' ? bytes.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10])) :
          ['.jpg','.jpeg'].includes(ext) ? bytes[0] === 255 && bytes[1] === 216 && bytes[2] === 255 :
          ext === '.gif' ? ['GIF87a','GIF89a'].includes(bytes.subarray(0,6).toString()) :
          ext === '.webp' && bytes.subarray(0,4).toString() === 'RIFF' && bytes.subarray(8,12).toString() === 'WEBP';
        if (!valid) { const error = new Error('The file content does not match its image format'); error.status=400; throw error; }
      }
      next();
    } catch (error) {
      await Promise.all(files.map(file => require('fs').promises.unlink(file.path).catch(() => {})));
      next(error);
    }
  });
}
module.exports = {
  single: field => validated(upload.single(field)),
  fields: fields => validated(upload.fields(fields)),
};
