/*
 * Datahoot — configuração do Supabase
 * Project Settings → API Keys (chave publishable/anon) e Data API (Project URL).
 * Deixe vazio para rodar em MODO DEMONSTRAÇÃO.
 * Nunca coloque aqui a chave secret / service_role.
 */
window.DATAHOOT_CONFIG = {
  SUPABASE_URL: 'https://tkwsjswfcprhywuefvrx.supabase.co',
  SUPABASE_ANON_KEY: 'sb_publishable_ilTYTWNGnuAeMTaalB2Wyw_8KQSUokA',
  // Login por nome de usuário: "usuarioGEPLANE" entra como "usuariogeplane@datahoot.app".
  // Crie o usuário no Supabase com esse e-mail (Authentication → Users → Add user).
  LOGIN_DOMAIN: 'datahoot.app',
};
