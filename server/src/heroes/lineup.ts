export function pickHeroes(heroes:{id:string,base:string}[],slots:number[]){
 const chosen=new Set<string>()
 return slots.map(i=>{
  while(chosen.has(heroes[i%heroes.length].base))i++
  const h=heroes[i%heroes.length]
  chosen.add(h.base)
  return h.id
 })
}
