import {createClient} from '@supabase/supabase-js';
const url=import.meta.env.VITE_SUPABASE_URL;
const key=import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY;
export const db=url&&key?createClient(url,key):null;
export const stages=['Draft','Submitted','Scrutiny','Survey','Approved','Notification','Award','Compensation','Rehabilitation','Possession','Closed'] as const;
export const kinds=['Notices','Objections','Awards','Compensation','Rehabilitation','Possession','Inspections','Grievances','Milestones'] as const;
export type Kind=typeof kinds[number];
export type Project={id:string;name:string;state:string;district:string;category:string;area:number;stage:string;deadline:string|null;created_at:string;owner_id:string};
export type Parcel={id:string;project_id:string;survey_no:string;area:number;latitude:number;longitude:number;status:string};
export type Entry={id:string;project_id:string;kind:Kind;title:string;status:string;amount:number;notes:string;due_date:string|null};
export type DocumentRow={id:string;project_id:string;name:string;path:string;created_at:string};
export const money=(v:number)=>new Intl.NumberFormat('en-IN',{style:'currency',currency:'INR',maximumFractionDigits:0}).format(v);
export function downloadCsv(rows:Record<string,unknown>[],name:string){if(!rows.length)return;const keys=Object.keys(rows[0]);const cell=(v:unknown)=>{let s=String(v??'');if(/^[=+@\-\t\r]/.test(s))s="'"+s;return '"'+s.replace(/"/g,'""')+'"'};const csv=[keys.map(cell).join(','),...rows.map(r=>keys.map(k=>cell(r[k])).join(','))].join('\n');const url=URL.createObjectURL(new Blob([csv],{type:'text/csv;charset=utf-8'}));const a=document.createElement('a');a.href=url;a.download=name+'.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000)}
