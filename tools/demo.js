// The page of examples/shapes.spr as it stands on claude.ai (see CLAUDE.md): the built file, with a line that says what to do and a description for searching.
//   node tools/demo.js out/index.html
const fs = require('fs'), path = require('path'), { build } = require('../build.js'), src = fs.readFileSync(path.join(__dirname, '..', 'examples', 'shapes.spr'), 'utf8');
let html = build(src, { name: 'shapes.spr', title: 'Shapes in three.spr' });
const put = (a, b) => { if (html.split(a).length !== 2) throw new Error(`the page has changed: where is ${a}?`); html = html.replace(a, () => b); };
put('<title>Shapes in three.spr</title>\n', `<title>Shapes in three.spr</title>
<meta name="claude:search" content="A 3D scene that runs in the page: twelve shapes (box, ball, ring, knot and so on) turn on a chequered floor under a blue sky, with shadows. Drag to look round, use the wheel or two fingers to go nearer, tap a shape to give it another colour. Made with three.spr, a library for 3D scenes in the Sprout language, in the manner of three.js.">
`);
put('</style>', `#how{position:fixed;inset:auto 0 max(18px,env(safe-area-inset-bottom));margin:0 auto;width:max-content;max-width:calc(100% - 32px);padding:9px 16px;border-radius:99px;background:rgba(16,20,24,.72);color:#fff;font:16px/1.35 system-ui,sans-serif;text-align:center;pointer-events:none;transition:opacity .6s}
#how.gone{opacity:0}
</style>`);
put('<p id="oops" hidden></p>', '<p id="oops" hidden></p><p id="how">Drag to look round, tap a shape to colour it</p>');
put('</body>', `<script>addEventListener('pointerup',()=>setTimeout(()=>document.getElementById('how').classList.add('gone'),2500),{once:true})</script>
</body>`);
fs.mkdirSync(path.dirname(process.argv[2]), { recursive: true }); fs.writeFileSync(process.argv[2], html);
