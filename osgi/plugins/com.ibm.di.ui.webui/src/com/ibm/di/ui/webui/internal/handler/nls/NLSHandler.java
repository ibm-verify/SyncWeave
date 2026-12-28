/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.ui.webui.internal.handler.nls;

import java.util.HashMap;
import java.util.Map;
import java.util.Properties;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.ws.rs.GET;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.PathParam;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.Context;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import jakarta.ws.rs.core.Response.Status;

/**
 * This handler converts the java language resource files to JSON objects.
 */
@Path("tdinls")

public class NLSHandler {
	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.CopyRight.OBJECT_CODE;

	@GET
	@Path("nls/{lang}/{file}")
	@Produces(MediaType.APPLICATION_JSON)
	public Response getMessageBundle(@Context HttpServletRequest req, @PathParam("lang") String language, @PathParam("file") String file) throws Exception {
		String propfile = getFilename(file);
		if(propfile == null)
			return Response.status(Status.NOT_FOUND).build();
		
		String lang = language.replaceAll("-", "_");
		int index = lang.indexOf("_");
		if(index != -1) {
			lang = lang.substring(0, index) + lang.substring(index).toUpperCase();
		}
		
		Properties p = new Properties();
		try {
			if("en".equals(lang))
				p.load(getClass().getResourceAsStream("/nls/" + propfile + ".properties"));
			else
				p.load(getClass().getResourceAsStream("/nls/" + propfile + "_" + lang + ".properties"));
			// Due to the way template expansion in dojo works we add a version of
			// a property if the name contains dots.
			addAlternateNames(p);
		} catch(NullPointerException npe) {
			return Response.status(Status.NOT_FOUND).build();
		}
		
		addStandardForms(p, lang);
		
		return Response.ok(p).build();
	}
	
	@GET
	@Path("nls/{file}")
	@Produces(MediaType.APPLICATION_JSON)
	/**
	 * This is the master NLS file that contains the root english fallback contents as well as
	 * a language code for each of the languages we support.
	 * 
	 * @param req
	 * @param file
	 * @return
	 * @throws Exception
	 */
	public Response getDefaultMessageBundle(@Context HttpServletRequest req, @PathParam("file") String file) throws Exception {
		String propfile = getFilename(file);
		if(propfile == null)
			return Response.status(Status.NOT_FOUND).build();
		
		Properties p = new Properties();
		p.load(getClass().getResourceAsStream("/nls/" + propfile + ".properties"));
		
		// Due to the way template expansion in dojo works we add a version of
		// a property if the name contains dots.
		addAlternateNames(p);
		
		// Add standard_forms.properties from tdiresource.jar
		addStandardForms(p, null);		

		HashMap<String, Object> res = new HashMap<String, Object>();
		res.put("root", p);
		
		res.put("en", true);
		res.put("de", true);
		res.put("es", true);
		res.put("fr", true);
		res.put("it", true);
		res.put("ja", true);
		res.put("ko", true);
		res.put("pt-br", true);
		res.put("zh-cn", true);
		res.put("zh-tw", true);
		
		return Response.ok(res).build();
	}

	private void addStandardForms(Properties target, String lang) {
		String resource = "/NLS/standard_forms";
		if(lang != null)
			resource += "_" + lang;
		resource += ".properties";
		
		Properties p = new Properties();
		try {
			p.load(getClass().getResourceAsStream(resource));
			target.putAll(p);
		} catch (Exception e) {
			p = null;
		}
	}

	private void addAlternateNames(Properties p) {
		Properties add = new Properties();
		for(Map.Entry<Object, Object> e : p.entrySet()) {
			String key = e.getKey().toString();
			if(key.indexOf(".") != -1) {
				String newkey = key.replaceAll("\\.", "_");
				add.setProperty(newkey, p.getProperty(key));
			}
		}
		for(Map.Entry<Object, Object> e : add.entrySet()) {
			p.setProperty(e.getKey().toString(), e.getValue().toString());
		}
	}

	private String getFilename(String file) {
		String propfile = file;
		if(propfile == null)
			return null;
		if(propfile.endsWith(".js"))
			propfile = propfile.substring(0, propfile.lastIndexOf(".js"));
		return propfile;
	}
}
