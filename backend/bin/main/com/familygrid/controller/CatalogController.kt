package com.familygrid.controller

import com.familygrid.model.BrandRequest
import com.familygrid.model.SizeRequest
import com.familygrid.model.UpdateBrandRequest
import com.familygrid.model.UpdateSizeRequest
import com.familygrid.service.CatalogService
import io.ktor.http.HttpStatusCode
import io.ktor.server.application.call
import io.ktor.server.auth.authenticate
import io.ktor.server.request.receive
import io.ktor.server.response.respond
import io.ktor.server.routing.Route
import io.ktor.server.routing.delete
import io.ktor.server.routing.get
import io.ktor.server.routing.patch
import io.ktor.server.routing.post
import io.ktor.server.routing.route

fun Route.catalogRoutes(catalog: CatalogService) {
    authenticate("familygrid-auth") {
        route("/api/brands") {
            get {
                call.respond(catalog.brands(query = call.optionalQueryText("q")))
            }
            post {
                call.respond(HttpStatusCode.Created, catalog.createBrand(call.receive<BrandRequest>()))
            }
            route("/{brandId}") {
                get {
                    call.respond(catalog.brand(call.pathId("brandId")))
                }
                patch {
                    call.respond(
                        catalog.updateBrand(
                            call.pathId("brandId"),
                            call.receive<UpdateBrandRequest>(),
                        ),
                    )
                }
                delete {
                    catalog.deleteBrand(call.pathId("brandId"))
                    call.respond(HttpStatusCode.NoContent)
                }
                route("/sizes") {
                    get {
                        call.respond(
                            catalog.sizes(
                                call.pathId("brandId"),
                                query = call.optionalQueryText("q"),
                                category = call.optionalQueryText("category", 80),
                                sizeSystem = call.optionalQueryText("sizeSystem", 40),
                            ),
                        )
                    }
                    post {
                        call.respond(
                            HttpStatusCode.Created,
                            catalog.createSize(
                                call.pathId("brandId"),
                                call.receive<SizeRequest>(),
                            ),
                        )
                    }
                }
            }
        }
        route("/api/sizes/{sizeId}") {
            get {
                call.respond(catalog.size(call.pathId("sizeId")))
            }
            patch {
                call.respond(
                    catalog.updateSize(
                        call.pathId("sizeId"),
                        call.receive<UpdateSizeRequest>(),
                    ),
                )
            }
            delete {
                catalog.deleteSize(call.pathId("sizeId"))
                call.respond(HttpStatusCode.NoContent)
            }
        }
    }
}
