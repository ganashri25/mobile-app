package com.familygrid.controller

import com.familygrid.model.CreateFamilyMemberRequest
import com.familygrid.model.CreateFamilyMemberSizeRequest
import com.familygrid.model.CreateFamilyRequest
import com.familygrid.model.UpdateFamilyMemberRequest
import com.familygrid.model.UpdateFamilyMemberSizeRequest
import com.familygrid.model.UpdateFamilyRequest
import com.familygrid.service.FamilyDataService
import com.familygrid.service.FamilyService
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

fun Route.familyRoutes(
    families: FamilyService,
    familyData: FamilyDataService,
) {
    authenticate("familygrid-auth") {
        route("/api/families") {
            get {
                call.respond(families.list(call.authenticatedUserId()))
            }
            post {
                call.respond(
                    HttpStatusCode.Created,
                    families.create(
                        call.authenticatedUserId(),
                        call.receive<CreateFamilyRequest>(),
                    ),
                )
            }
            route("/{familyId}") {
                get {
                    call.respond(
                        families.get(
                            call.authenticatedUserId(),
                            call.pathId("familyId"),
                        ),
                    )
                }
                patch {
                    call.respond(
                        families.update(
                            call.authenticatedUserId(),
                            call.pathId("familyId"),
                            call.receive<UpdateFamilyRequest>(),
                        ),
                    )
                }
                delete {
                    families.delete(call.authenticatedUserId(), call.pathId("familyId"))
                    call.respond(HttpStatusCode.NoContent)
                }

                route("/members") {
                    get {
                        call.respond(
                            families.members(
                                call.authenticatedUserId(),
                                call.pathId("familyId"),
                                query = call.optionalQueryText("q"),
                                relationship = call.optionalQueryText("relationship", 80),
                            ),
                        )
                    }
                    post {
                        call.respond(
                            HttpStatusCode.Created,
                            families.addMember(
                                call.authenticatedUserId(),
                                call.pathId("familyId"),
                                call.receive<CreateFamilyMemberRequest>(),
                            ),
                        )
                    }
                    route("/{memberId}") {
                        get {
                            call.respond(
                                families.member(
                                    call.authenticatedUserId(),
                                    call.pathId("familyId"),
                                    call.pathId("memberId"),
                                ),
                            )
                        }
                        patch {
                            call.respond(
                                families.updateMember(
                                    call.authenticatedUserId(),
                                    call.pathId("familyId"),
                                    call.pathId("memberId"),
                                    call.receive<UpdateFamilyMemberRequest>(),
                                ),
                            )
                        }
                        delete {
                            families.removeMember(
                                call.authenticatedUserId(),
                                call.pathId("familyId"),
                                call.pathId("memberId"),
                            )
                            call.respond(HttpStatusCode.NoContent)
                        }
                        route("/measurements") {
                            get {
                                call.respond(
                                    familyData.measurements(
                                        call.authenticatedUserId(),
                                        call.pathId("familyId"),
                                        call.pathId("memberId"),
                                    ),
                                )
                            }
                            post {
                                call.respond(
                                    HttpStatusCode.Created,
                                    familyData.createMeasurement(
                                        call.authenticatedUserId(),
                                        call.pathId("familyId"),
                                        call.pathId("memberId"),
                                        call.receive(),
                                    ),
                                )
                            }
                            route("/{measurementId}") {
                                get {
                                    call.respond(
                                        familyData.measurement(
                                            call.authenticatedUserId(),
                                            call.pathId("familyId"),
                                            call.pathId("memberId"),
                                            call.pathId("measurementId"),
                                        ),
                                    )
                                }
                                patch {
                                    call.respond(
                                        familyData.updateMeasurement(
                                            call.authenticatedUserId(),
                                            call.pathId("familyId"),
                                            call.pathId("memberId"),
                                            call.pathId("measurementId"),
                                            call.receive(),
                                        ),
                                    )
                                }
                                delete {
                                    familyData.deleteMeasurement(
                                        call.authenticatedUserId(),
                                        call.pathId("familyId"),
                                        call.pathId("memberId"),
                                        call.pathId("measurementId"),
                                    )
                                    call.respond(HttpStatusCode.NoContent)
                                }
                            }
                            route("/sizes") {
                                get {
                                    call.respond(
                                        familyData.memberSizes(
                                            call.authenticatedUserId(),
                                            call.pathId("familyId"),
                                            call.pathId("memberId"),
                                        ),
                                    )
                                }
                                post {
                                    call.respond(
                                        HttpStatusCode.Created,
                                        familyData.createMemberSize(
                                            call.authenticatedUserId(),
                                            call.pathId("familyId"),
                                            call.pathId("memberId"),
                                            call.receive<CreateFamilyMemberSizeRequest>(),
                                        ),
                                    )
                                }
                                route("/{memberSizeId}") {
                                    get {
                                        call.respond(
                                            familyData.memberSize(
                                                call.authenticatedUserId(),
                                                call.pathId("familyId"),
                                                call.pathId("memberId"),
                                                call.pathId("memberSizeId"),
                                            ),
                                        )
                                    }
                                    patch {
                                        call.respond(
                                            familyData.updateMemberSize(
                                                call.authenticatedUserId(),
                                                call.pathId("familyId"),
                                                call.pathId("memberId"),
                                                call.pathId("memberSizeId"),
                                                call.receive<UpdateFamilyMemberSizeRequest>(),
                                            ),
                                        )
                                    }
                                    delete {
                                        familyData.deleteMemberSize(
                                            call.authenticatedUserId(),
                                            call.pathId("familyId"),
                                            call.pathId("memberId"),
                                            call.pathId("memberSizeId"),
                                        )
                                        call.respond(HttpStatusCode.NoContent)
                                    }
                                }
                            }
                        }
                    }
                }

                route("/purchases") {
                    get {
                        call.respond(
                            familyData.purchases(
                                call.authenticatedUserId(),
                                call.pathId("familyId"),
                                query = call.optionalQueryText("q"),
                                memberId = call.optionalQueryId("memberId"),
                                brandId = call.optionalQueryId("brandId"),
                            ),
                        )
                    }
                    post {
                        call.respond(
                            HttpStatusCode.Created,
                            familyData.createPurchase(
                                call.authenticatedUserId(),
                                call.pathId("familyId"),
                                call.receive(),
                            ),
                        )
                    }
                    route("/{purchaseId}") {
                        get {
                            call.respond(
                                familyData.purchase(
                                    call.authenticatedUserId(),
                                    call.pathId("familyId"),
                                    call.pathId("purchaseId"),
                                ),
                            )
                        }
                        patch {
                            call.respond(
                                familyData.updatePurchase(
                                    call.authenticatedUserId(),
                                    call.pathId("familyId"),
                                    call.pathId("purchaseId"),
                                    call.receive(),
                                ),
                            )
                        }
                        delete {
                            familyData.deletePurchase(
                                call.authenticatedUserId(),
                                call.pathId("familyId"),
                                call.pathId("purchaseId"),
                            )
                            call.respond(HttpStatusCode.NoContent)
                        }
                    }
                }

                route("/notes") {
                    get {
                        val userId = call.authenticatedUserId()
                        val familyId = call.pathId("familyId")
                        val familyMemberId = call.optionalQueryId("familyMemberId")
                        if (familyMemberId != null) {
                            call.respond(
                                familyData.notesForMember(userId, familyId, familyMemberId),
                            )
                        } else {
                            call.respond(familyData.notes(userId, familyId))
                        }
                    }
                    post {
                        call.respond(
                            HttpStatusCode.Created,
                            familyData.createNote(
                                call.authenticatedUserId(),
                                call.pathId("familyId"),
                                call.receive(),
                            ),
                        )
                    }
                    route("/{noteId}") {
                        get {
                            call.respond(
                                familyData.note(
                                    call.authenticatedUserId(),
                                    call.pathId("familyId"),
                                    call.pathId("noteId"),
                                ),
                            )
                        }
                        patch {
                            call.respond(
                                familyData.updateNote(
                                    call.authenticatedUserId(),
                                    call.pathId("familyId"),
                                    call.pathId("noteId"),
                                    call.receive(),
                                ),
                            )
                        }
                        delete {
                            familyData.deleteNote(
                                call.authenticatedUserId(),
                                call.pathId("familyId"),
                                call.pathId("noteId"),
                            )
                            call.respond(HttpStatusCode.NoContent)
                        }
                    }
                }
            }
        }
    }
}
