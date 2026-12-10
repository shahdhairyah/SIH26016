import {useEffect,useRef} from 'react';
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';
import type {Parcel} from './lib';
export default function MapView({rows}:{rows:Parcel[]}){const ref=useRef<HTMLDivElement>(null);useEffect(()=>{if(!ref.current)return;const map=L.map(ref.current).setView([22.6,78.9],5);L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png',{maxZoom:19,attribution:'&copy; OpenStreetMap contributors'}).addTo(map);const group=L.featureGroup().addTo(map);rows.forEach(p=>{const node=document.createElement('div');node.textContent=p.survey_no+' · '+p.area+' ha · '+p.status;L.circleMarker([p.latitude,p.longitude],{radius:8,color:'#0d766e',fillOpacity:.8}).bindPopup(node).addTo(group)});if(rows.length)map.fitBounds(group.getBounds().pad(.15),{maxZoom:14});return()=>{map.remove()}},[rows]);return <div className="map" ref={ref} aria-label="Land parcel locations"/>}
