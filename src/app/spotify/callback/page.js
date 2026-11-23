"use client";
import {useEffect,useState} from 'react';
import Link from 'next/link';
import {finishSpotify} from '@/domaines/statistiques/services/spotify';
let completion;
export default function SpotifyCallback(){const [message,setMessage]=useState('Connexion Spotify en cours…');useEffect(()=>{let alive=true;completion ||= finishSpotify();completion.then(({returnTo,expectedUserId})=>{if(alive){const destination=new URL(returnTo,location.origin);if(expectedUserId)destination.searchParams.set('audivaUserId',expectedUserId);location.replace(`${destination.pathname}${destination.search}${destination.hash}`);}}).catch(e=>{if(alive)setMessage(e.message);});return()=>{alive=false;};},[]);return <main className="p-10 text-white"><p role="status">{message}</p><Link className="mt-6 block text-[#76eee9]" href="/statistiques">Retour aux statistiques</Link></main>;}
