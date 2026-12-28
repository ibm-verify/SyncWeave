/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.tdi.rest;

import java.util.HashMap;
import java.util.Map;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.ws.rs.Consumes;
import jakarta.ws.rs.GET;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.Context;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;

/**
 * @author stadheim
 *
 */
@Path("admin")
public class MasterServer {
	
	public static final String SERVER_HOSTNAME = "serverHostname";
	public static final String SERVER_IP_ADDRESS = "serverIPAddress";
	public static final String SERVER_ID = "serverId";
	public static final String MEMORY_MAX = "memoryMax";
	public static final String MEMORY_FREE = "memoryFree";
	public static final String MEMORY_TOTAL = "memoryTotal";
	
	private Map<String,Map<String,Object>> map = new HashMap<String, Map<String,Object>>();

	public MasterServer() {
		System.out.println("Master server enabled at /admin");
	}
	
	@GET
	@Produces(MediaType.APPLICATION_JSON)
	public Response getStatus(@Context HttpServletRequest request) throws Exception {
		Map<String,Object> map = new HashMap<String, Object>();
		map.put(SERVER_ID, getMasterID());
		map.put(SERVER_IP_ADDRESS, request.getLocalAddr());
		map.put(SERVER_HOSTNAME, request.getLocalName());
		updateServerInfo(map);
		return Response.ok(this.map).build();
	}
	
	@POST
	@Consumes(MediaType.APPLICATION_JSON)
	public Response postStatus(@Context HttpServletRequest request, Map<String,Object> postData) throws Exception {
		updateServerInfo(postData);
		return Response.ok().build();
	}
	
	private void updateServerInfo(Map<String,Object> data) {
		String serverId = (String) data.get(SERVER_ID);
		System.out.println("[master] received data from " + serverId );
		map.put(serverId , data);
	}
	
	private String getMasterID() {
		String serverId = System.getProperty("com.ibm.di.server.id");
		String masterId = System.getProperty("com.ibm.tdi.rest.master.id");
		if(masterId != null && masterId.trim().length() > 0)
			return masterId;
		else
			return serverId;
	}
	
}
