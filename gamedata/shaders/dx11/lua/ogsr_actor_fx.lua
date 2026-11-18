function element_0(shader, t_base, t_second, t_detail)
	shader:begin("stub_screen_space", "ogsr_actor_fx")
		:zb(false, false)

	shader:dx10texture("s_image", "$user$backbuffer")
	shader:dx10texture("s_fx_hit", "shaders\\actor_fx\\hit")
	shader:dx10texture("s_fx_hit_n", "shaders\\actor_fx\\hit_n")
	shader:dx10texture("s_fx_bleeding", "shaders\\actor_fx\\bleeding")
	shader:dx10texture("s_fx_electro", "shaders\\actor_fx\\electro")
	shader:dx10texture("s_fx_electro_noise", "shaders\\actor_fx\\electro_noise")
	shader:dx10texture("s_fx_fire", "shaders\\actor_fx\\fire")
	shader:dx10texture("s_fx_fire_mask", "shaders\\actor_fx\\fire_mask")
	shader:dx10texture("s_fx_chemical", "shaders\\actor_fx\\chemical")
	shader:dx10texture("s_fx_chemical_mask", "shaders\\actor_fx\\chemical_mask")
	shader:dx10texture("s_fx_psy", "shaders\\actor_fx\\psy")
	shader:dx10texture("s_fx_clouds", "shaders\\actor_fx\\clouds")

	shader:dx10sampler("smp_nofilter")
	shader:dx10sampler("smp_rtlinear")
	shader:dx10sampler("smp_linear")
end

function element_1(shader, t_base, t_second, t_detail)
	shader:begin("stub_screen_space", "ogsr_actor_fx_lids")
		:zb(false, false)
		:blend(true, blend.srcalpha, blend.invsrcalpha)
end
