import { createClient } from 'npm:@supabase/supabase-js@2';

type Payload = {
  action: 'create_barber' | 'delete_barber';
  email?: string;
  full_name?: string;
  phone_number?: string;
  password?: string;
  barber_id?: string;
};

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const body = (await request.json()) as Payload;
    const authHeader = request.headers.get('Authorization');

    if (!authHeader) {
      return new Response(JSON.stringify({ error: 'Missing auth header' }), {
        status: 401,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const supabase = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
    );

    const token = authHeader.replace('Bearer ', '');
    const {
      data: { user },
      error: userError,
    } = await supabase.auth.getUser(token);

    if (userError || !user) {
      return new Response(JSON.stringify({ error: 'Unauthorized' }), {
        status: 401,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const { data: profile } = await supabase
      .from('users')
      .select('role')
      .eq('id', user.id)
      .single();

    if (profile?.role !== 'SUPER_ADMIN') {
      return new Response(JSON.stringify({ error: 'Forbidden' }), {
        status: 403,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    if (body.action === 'create_barber') {
      const { email, full_name, password, phone_number } = body;

      if (!email || !full_name || !password) {
        throw new Error('email, full_name and password are required');
      }

      const { data, error } = await supabase.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        user_metadata: { full_name, phone_number },
      });

      if (error || !data.user) {
        throw error ?? new Error('Unable to create barber');
      }

      await supabase.from('users').upsert({
        id: data.user.id,
        email,
        full_name,
        phone_number,
        role: 'BARBER',
        is_active: true,
      });

      const { data: barberRow, error: barberError } = await supabase
        .from('barbers')
        .insert({
          name: full_name,
          phone_number,
          user_id: data.user.id,
          is_active: true,
        })
        .select()
        .single();

      if (barberError || !barberRow) {
        throw barberError ?? new Error('Unable to create barber profile');
      }

      return new Response(JSON.stringify({ success: true, id: barberRow.id }), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    if (body.action === 'delete_barber') {
      if (!body.barber_id) {
        throw new Error('barber_id is required');
      }

      const { data: barberProfile, error: barberProfileError } = await supabase
        .from('barbers')
        .select('id, user_id')
        .eq('id', body.barber_id)
        .single();

      if (barberProfileError || !barberProfile) {
        throw barberProfileError ?? new Error('Barber not found');
      }

      await supabase
        .from('barbers')
        .delete()
        .eq('id', body.barber_id);

      if (barberProfile.user_id) {
        await supabase
          .from('users')
          .delete()
          .eq('id', barberProfile.user_id);
        await supabase.auth.admin.deleteUser(barberProfile.user_id);
      }

      return new Response(JSON.stringify({ success: true }), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    return new Response(JSON.stringify({ error: 'Unsupported action' }), {
      status: 400,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  } catch (error) {
    return new Response(
      JSON.stringify({
        error: error instanceof Error ? error.message : 'Unknown error',
      }),
      {
        status: 400,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      },
    );
  }
});
