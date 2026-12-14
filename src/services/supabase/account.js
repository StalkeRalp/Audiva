import { getSupabaseBrowserClient } from "@/services/supabase/client";

export async function loadCloudAccount(userId) {
  const client = getSupabaseBrowserClient();
  const [{ data: profile, error: profileError }, { data: preferences, error: preferencesError }, { data: contact, error: contactError }] = await Promise.all([
    client.from("audiva_profiles").select("id,username,display_name,bio,avatar_path,profile_visibility").eq("id", userId).single(),
    client.from("audiva_user_preferences").select("*").eq("user_id", userId).single(),
    client.from("audiva_profile_private").select("phone,latitude,longitude,location_accuracy_m,location_captured_at").eq("user_id", userId).maybeSingle(),
  ]);
  if (profileError) throw profileError;
  if (preferencesError) throw preferencesError;
  if (contactError && contactError.code !== "42P01" && contactError.code !== "PGRST205") throw contactError;
  let avatar = "";
  if (profile.avatar_path) {
    const { data } = await client.storage.from("audiva-avatars").createSignedUrl(profile.avatar_path, 3600);
    avatar = data?.signedUrl || "";
  }
  const authUser = (await client.auth.getUser()).data.user;
  return { profile: { name: profile.display_name || "", email: authUser?.email || "", phone: contact?.phone || authUser?.phone || "", location: contact?.latitude != null && contact?.longitude != null ? { latitude: contact.latitude, longitude: contact.longitude, accuracy: contact.location_accuracy_m, capturedAt: contact.location_captured_at } : null, bio: profile.bio || "", avatar, avatarPath: profile.avatar_path || "", username: profile.username }, preferences };
}

export async function saveCloudAccount(userId, profile, localPreferences, cloudPreferences) {
  const client = getSupabaseBrowserClient();
  const { data: old, error: readError } = await client.from("audiva_profiles").select("avatar_path").eq("id", userId).single();
  if (readError) throw readError;
  let avatarPath = profile.avatarPath || null;
  if (profile.avatar?.startsWith("data:image/")) {
    const blob = await (await fetch(profile.avatar)).blob();
    const ext = blob.type.includes("png") ? "png" : blob.type.includes("webp") ? "webp" : "jpg";
    avatarPath = `${userId}/${crypto.randomUUID()}.${ext}`;
    const { error } = await client.storage.from("audiva-avatars").upload(avatarPath, blob, { contentType: blob.type, upsert: false });
    if (error) throw error;
  } else if (!profile.avatar) avatarPath = null;

  const { error: profileError } = await client.from("audiva_profiles").update({ display_name: profile.name.trim(), bio: String(profile.bio || "").trim(), avatar_path: avatarPath }).eq("id", userId);
  if (profileError) throw profileError;
  const location = profile.location;
  const contactPayload = {
    user_id: userId,
    phone: String(profile.phone || "").trim() || null,
    latitude: Number.isFinite(Number(location?.latitude)) ? Number(location.latitude) : null,
    longitude: Number.isFinite(Number(location?.longitude)) ? Number(location.longitude) : null,
    location_accuracy_m: Number.isFinite(Number(location?.accuracy)) ? Number(location.accuracy) : null,
    location_captured_at: location?.capturedAt || null,
  };
  if (contactPayload.latitude === null || contactPayload.longitude === null) {
    contactPayload.latitude = null;
    contactPayload.longitude = null;
    contactPayload.location_accuracy_m = null;
    contactPayload.location_captured_at = null;
  }
  const { error: contactError } = await client.from("audiva_profile_private").upsert(contactPayload, { onConflict: "user_id" });
  if (contactError) throw new Error("Exécutez supabase/sql/009_marketplace_storage_profile_contact.sql dans Supabase avant d’enregistrer le téléphone ou la position.");
  const { error: prefsError } = await client.from("audiva_user_preferences").update({
    allow_friend_requests: Boolean(localPreferences.allowFriends),
    allow_activity_sharing: Boolean(localPreferences.showStats),
    allow_notifications: Boolean(localPreferences.newMessages),
    sync_library_metadata: Boolean(cloudPreferences.sync_library_metadata),
    sync_listening_history: Boolean(cloudPreferences.sync_listening_history),
    sync_favorites: Boolean(cloudPreferences.sync_favorites),
    sync_playlists: Boolean(cloudPreferences.sync_playlists),
    sync_recommendations: Boolean(cloudPreferences.sync_recommendations),
    preferences: localPreferences,
  }).eq("user_id", userId);
  if (prefsError) throw prefsError;
  if (old.avatar_path && old.avatar_path !== avatarPath) await client.storage.from("audiva-avatars").remove([old.avatar_path]);
  return avatarPath;
}
