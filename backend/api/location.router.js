const router=require('express').Router();
const {success,failure}=require('./common/response');
router.use(require('./auth/token_validation').checkToken);
const cache=new Map();let nextRequest=0;let queue=Promise.resolve();
async function search(query) {
  const key=query.toLowerCase();const stored=cache.get(key);
  if(stored && stored.expires>Date.now())return stored.items;
  const run=queue.then(async()=>{
    const wait=Math.max(0,nextRequest-Date.now());if(wait)await new Promise(r=>setTimeout(r,wait));
    nextRequest=Date.now()+1100;
    const url=new URL(process.env.GEOCODING_API_URL || 'https://photon.komoot.io/api/');
    url.searchParams.set('q',query);url.searchParams.set('limit','6');url.searchParams.set('lang','en');
    url.searchParams.set('bbox','60,23,78,38');
    const response=await fetch(url,{headers:{'User-Agent':'PetAdoption/1.0 (meetup place search)'},signal:AbortSignal.timeout(12000)});
    if(!response.ok)throw new Error('Place lookup unavailable');
    const data=await response.json();
    const items=(data.features||[]).map(item=>{
      const p=item.properties||{},coordinates=item.geometry?.coordinates||[];
      return {address:[p.name,p.street,p.city||p.district,p.state,p.country].filter(Boolean).filter((v,i,a)=>a.indexOf(v)===i).join(', '),
        latitude:coordinates[1],longitude:coordinates[0]};
    }).filter(p=>p.address&&Number.isFinite(p.latitude)&&Number.isFinite(p.longitude));
    if(cache.size>=200)cache.delete(cache.keys().next().value);
    cache.set(key,{items,expires:Date.now()+24*60*60*1000});return items;
  });queue=run.catch(()=>{});return run;
}
router.get('/search',async(req,res)=>{
  const q=String(req.query.q||'').trim();if(q.length<3||q.length>255)return failure(res,400,'Enter a place name between 3 and 255 characters');
  try{return success(res,await search(q));}catch{return failure(res,503,'Place search is unavailable. Try again or choose a city and tap the map.');}
});
router.get('/reverse',async(req,res)=>{
  const lat=Number(req.query.lat);
  const lon=Number(req.query.lon);
  if(!Number.isFinite(lat)||!Number.isFinite(lon)||Math.abs(lat)>90||Math.abs(lon)>180)return failure(res,400,'Invalid coordinates');
  try{
    const response=await fetch(`https://nominatim.openstreetmap.org/reverse?format=json&lat=${lat}&lon=${lon}&addressdetails=1&accept-language=en`,{headers:{'User-Agent':'PetAdoption/1.0 (meetup location geocoding)'},signal:AbortSignal.timeout(6000)});
    if(!response.ok)throw new Error('Reverse geocode failed');
    const data=await response.json();
    return success(res,data);
  }catch{
    return failure(res,503,'Reverse geocode unavailable');
  }
});
module.exports={router,search};
