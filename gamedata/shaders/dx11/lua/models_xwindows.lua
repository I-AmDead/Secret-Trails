function normal(shader, t_base, t_second, t_detail)
	shader:begin("ogsr_glass", "ogsr_glass")
		:zb(true,false)
		:blend(true,blend.srcalpha,blend.invsrcalpha)
		:sorting(3,true)

	shader:dx10texture("s_base", t_base)
	shader:dx10texture("s_env", "$user$env_s0")
	shader:dx10texture("s_accumulator", "$user$accum")
	shader:dx10texture("s_screen", "$user$reflection")
	shader:dx10texture("s_glass", "fx\\glass_normal")

	shader:dx10sampler("smp_base")
	shader:dx10sampler("smp_rtlinear")
	shader:dx10sampler("smp_nofilter")
end

function l_special(shader, t_base, t_second, t_detail)
	shader:begin("model_distort4glass", "models_distort")
		:sorting(3, true)
		:blend(true,blend.srcalpha,blend.invsrcalpha)
		:zb(true,false)
		:distort(true)

	shader:dx10texture("s_base", t_base)
	shader:dx10texture("s_distort", "pfx\\pfx_dist_glass")
	shader:dx10sampler("smp_linear")
end