function normal(shader, t_base, t_second, t_detail)
	shader:begin("model_def_lplanes", "models_condition")
		:zb(true,false)
		:blend(true,blend.srcalpha,blend.one)
		:sorting(2, true)
		:scope_pass(true)

	shader:dx10texture("s_base", t_base)
	shader:dx10sampler("smp_base")
end