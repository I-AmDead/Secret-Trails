function normal(shader, t_base, t_second, t_detail)
	shader:begin("stub_screen_space", "postprocess_taa")
		:zb(false, false)

	shader:dx10texture("t_current", "$user$backbuffer")
	shader:dx10texture("t_previous", "$user$backbuffer_previous")
	shader:dx10texture("t_motion_vectors", "$user$velocity")
	shader:dx10texture("t_zbuffer", "$user$zbuffer")
	shader:dx10sampler("smp_rtlinear")
	shader:dx10sampler("smp_nofilter")
end